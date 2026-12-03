"""Utilidades para gestión, consulta y rotación de respaldos de PostgreSQL."""

from __future__ import annotations

from datetime import datetime
import json
import os
from pathlib import Path
import shutil
import subprocess
import time
from typing import Any

ROOT_DIR = Path(__file__).resolve().parent.parent
PGDATA_DIR = ROOT_DIR / ".pgdata"
BACKUP_DIR = ROOT_DIR / "backups"
HISTORY_FILE = BACKUP_DIR / "backup_history.jsonl"
LOG_FILE = BACKUP_DIR / "backup.log"
BACKUP_ENV_FILE = ROOT_DIR / "db" / "backup.env"
BACKUP_SCRIPT = ROOT_DIR / "db" / "respaldo_bd.sh"
PG_CTL = Path("/usr/lib64/postgresql-18/bin/pg_ctl")


def formatear_tamano(size_bytes: int) -> str:
    """Convierte un tamaño en bytes a una cadena legible."""
    if size_bytes < 0:
        return "0 B"
    unidades = ["B", "KB", "MB", "GB", "TB"]
    valor = float(size_bytes)
    for unidad in unidades:
        if valor < 1024.0 or unidad == unidades[-1]:
            if unidad == "B":
                return f"{int(valor)} B"
            return f"{valor:.2f} {unidad}"
        valor /= 1024.0
    return f"{size_bytes} B"


def leer_config_respaldo(env_path: Path = BACKUP_ENV_FILE) -> dict[str, str]:
    """Lee pares clave=valor de un archivo .env sin ejecutar código shell."""
    config: dict[str, str] = {}
    if not env_path.is_file():
        return config
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in {"'", '"'}:
            value = value[1:-1]
        if key:
            config[key] = value
    return config


def seleccionar_archivos_expirados(
    archivos: list[tuple[Path, float]],
    dias_retencion: int,
    minimo_conservar: int,
    ahora: float | None = None,
) -> list[Path]:
    """Devuelve rutas a eliminar respetando el mínimo de copias más recientes."""
    if dias_retencion < 0:
        return []
    referencia = time.time() if ahora is None else ahora
    limite = referencia - (dias_retencion * 86400)
    ordenados = sorted(archivos, key=lambda item: item[1], reverse=True)
    conservar = max(0, minimo_conservar)
    return [ruta for idx, (ruta, mtime) in enumerate(ordenados) if idx >= conservar and mtime < limite]


def rotar_respaldos_locales(
    backup_dir: Path = BACKUP_DIR,
    dias_retencion: int = 7,
    minimo_conservar: int = 3,
) -> int:
    """Elimina respaldos .dump.gpg locales expirados conservando un mínimo reciente."""
    if not backup_dir.is_dir():
        return 0
    candidatos = [(ruta, ruta.stat().st_mtime) for ruta in backup_dir.glob("*.dump.gpg") if ruta.is_file()]
    expirados = seleccionar_archivos_expirados(candidatos, dias_retencion, minimo_conservar)
    eliminados = 0
    for ruta in expirados:
        ruta.unlink(missing_ok=True)
        eliminados += 1
    return eliminados


def leer_historial_respaldos(
    history_path: Path = HISTORY_FILE,
    limite: int = 50,
) -> list[dict[str, Any]]:
    """Lee las entradas del historial JSONL ordenadas de la más reciente a la más antigua."""
    if not history_path.is_file():
        return []
    registros: list[dict[str, Any]] = []
    for raw_line in history_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line:
            continue
        try:
            item = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(item, dict):
            registros.append(item)
    registros.reverse()
    return registros[: max(0, limite)]


def listar_respaldos_locales(backup_dir: Path = BACKUP_DIR) -> list[dict[str, Any]]:
    """Lista los archivos .dump.gpg almacenados localmente ordenados por fecha descendente."""
    if not backup_dir.is_dir():
        return []
    archivos = sorted(
        (ruta for ruta in backup_dir.glob("*.dump.gpg") if ruta.is_file()),
        key=lambda p: p.stat().st_mtime,
        reverse=True,
    )
    resultado: list[dict[str, Any]] = []
    for ruta in archivos:
        stat = ruta.stat()
        resultado.append(
            {
                "archivo": ruta.name,
                "tamano_bytes": stat.st_size,
                "tamano": formatear_tamano(stat.st_size),
                "modificado": datetime.fromtimestamp(stat.st_mtime).strftime("%Y-%m-%d %H:%M:%S"),
            }
        )
    return resultado


def parsear_salida_rclone_lsf(salida: str) -> list[dict[str, Any]]:
    """Convierte la salida de `rclone lsf --format pst` en una lista estructurada."""
    elementos: list[dict[str, Any]] = []
    for raw_line in salida.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        partes = line.split(";")
        if len(partes) < 3:
            continue
        nombre, tamano_str, fecha = partes[0], partes[1], partes[2]
        tamano = int(tamano_str) if tamano_str.isdigit() else 0
        elementos.append(
            {
                "archivo": nombre,
                "tamano_bytes": tamano,
                "tamano": formatear_tamano(tamano),
                "modificado": fecha,
            }
        )
    elementos.sort(key=lambda item: item["modificado"], reverse=True)
    return elementos


def _ejecutar_comando(
    cmd: list[str],
    timeout: int = 15,
    env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str] | None:
    """Ejecuta un comando corto devolviendo CompletedProcess o None si el binario no existe."""
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=env, check=False)
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return None


def _entorno_rclone() -> dict[str, str]:
    """Prepara variables de entorno no interactivas para rclone."""
    env = dict(os.environ)
    env["RCLONE_ASK_PASSWORD"] = "false"
    cfg = leer_config_respaldo()
    if cfg.get("RCLONE_CONFIG_PASS"):
        env["RCLONE_CONFIG_PASS"] = cfg["RCLONE_CONFIG_PASS"]
    return env


def _remoto_rclone_configurado(remote: str) -> bool:
    """Comprueba si el prefijo remoto de rclone existe en `rclone listremotes`."""
    if not remote or ":" not in remote:
        return False
    prefijo = f"{remote.split(':', 1)[0]}:"
    res = _ejecutar_comando(["rclone", "listremotes"], timeout=10, env=_entorno_rclone())
    if res is None or res.returncode != 0:
        return False
    remotos = {linea.strip() for linea in res.stdout.splitlines() if linea.strip()}
    return prefijo in remotos


def obtener_estado_timer(timer_name: str = "kai-backup.timer") -> dict[str, Any]:
    """Consulta el estado del temporizador systemd de usuario."""
    res = _ejecutar_comando(
        [
            "systemctl",
            "--user",
            "show",
            timer_name,
            "--property=ActiveState,UnitFileState,NextElapseUSecRealtime",
            "--no-pager",
        ],
        timeout=10,
    )
    if res is None or res.returncode != 0:
        return {"activo": False, "habilitado": False, "proxima_ejecucion": "No disponible"}
    datos: dict[str, str] = {}
    for linea in res.stdout.splitlines():
        if "=" in linea:
            k, v = linea.split("=", 1)
            datos[k.strip()] = v.strip()
    activo = datos.get("ActiveState") == "active"
    habilitado = datos.get("UnitFileState") == "enabled"
    proxima = datos.get("NextElapseUSecRealtime") or "Sin programar"
    if not activo and proxima == "":
        proxima = "Inactivo"
    return {"activo": activo, "habilitado": habilitado, "proxima_ejecucion": proxima}


def obtener_estado_sistema() -> dict[str, Any]:
    """Recopila el estado de PostgreSQL, configuración, GPG, rclone y temporizador."""
    pg_res = _ejecutar_comando([str(PG_CTL), "-D", str(PGDATA_DIR), "status"], timeout=10)
    postgres_activo = pg_res is not None and pg_res.returncode == 0

    config = leer_config_respaldo()
    env_existe = BACKUP_ENV_FILE.is_file()
    remote = config.get("RCLONE_REMOTE", "")
    passphrase_path = Path(config.get("GPG_PASSPHRASE_FILE", str(ROOT_DIR / "db" / ".gpg_passphrase")))
    gpg_listo = shutil.which("gpg") is not None and passphrase_path.is_file() and passphrase_path.stat().st_size > 0

    rclone_instalado = shutil.which("rclone") is not None
    rclone_remoto_ok = rclone_instalado and _remoto_rclone_configurado(remote)
    timer = obtener_estado_timer()

    return {
        "postgres_activo": postgres_activo,
        "env_existe": env_existe,
        "gpg_listo": gpg_listo,
        "rclone_instalado": rclone_instalado,
        "rclone_remoto_ok": rclone_remoto_ok,
        "rclone_remote": remote,
        "timer": timer,
    }


def listar_respaldos_nube(remote: str | None = None) -> tuple[list[dict[str, Any]], str | None]:
    """Lista las copias .dump.gpg almacenadas en el remoto configurado de rclone."""
    if shutil.which("rclone") is None:
        return [], "rclone no está instalado en el sistema."
    destino = remote if remote is not None else leer_config_respaldo().get("RCLONE_REMOTE", "")
    if not destino:
        return [], "Falta RCLONE_REMOTE en db/backup.env."
    if not _remoto_rclone_configurado(destino):
        return [], f"El remoto '{destino.split(':', 1)[0]}:' no está configurado en rclone."

    res = _ejecutar_comando(
        ["rclone", "lsf", destino, "--format", "pst", "--include", "*.dump.gpg"],
        timeout=30,
        env=_entorno_rclone(),
    )
    if res is None:
        return [], "Tiempo de espera agotado al consultar la nube."
    if res.returncode != 0:
        return [], res.stderr.strip() or "No se pudo listar el remoto en la nube."
    return parsear_salida_rclone_lsf(res.stdout), None


def ejecutar_respaldo_manual(timeout: int = 300) -> tuple[bool, str]:
    """Ejecuta el script de respaldo requiriendo que PostgreSQL esté activo."""
    if not BACKUP_SCRIPT.is_file():
        return False, f"No existe el script {BACKUP_SCRIPT}."
    try:
        res = subprocess.run(
            ["bash", str(BACKUP_SCRIPT), "--require-running"],
            cwd=str(ROOT_DIR),
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
    except subprocess.TimeoutExpired:
        return False, f"El respaldo superó el límite de {timeout} segundos."
    salida = "\n".join(part for part in [res.stdout.strip(), res.stderr.strip()] if part)
    return res.returncode == 0, salida or ("Respaldo completado." if res.returncode == 0 else "Error al ejecutar el respaldo.")
