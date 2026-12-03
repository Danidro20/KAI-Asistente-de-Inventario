#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PGDATA_DIR="${PGDATA_DIR:-${ROOT_DIR}/.pgdata}"
BACKUP_DIR="${BACKUP_DIR:-${ROOT_DIR}/backups}"
BACKUP_ENV_FILE="${BACKUP_ENV_FILE:-${ROOT_DIR}/db/backup.env}"
PG_CTL="${PG_CTL:-/usr/lib64/postgresql-18/bin/pg_ctl}"
PG_DUMP="${PG_DUMP:-/usr/lib64/postgresql-18/bin/pg_dump}"

if [ -x "${ROOT_DIR}/.venv_linux/bin/python" ]; then
    PYTHON_BIN="${ROOT_DIR}/.venv_linux/bin/python"
else
    PYTHON_BIN="$(command -v python3 || true)"
fi

REQUIRE_RUNNING=0
for arg in "$@"; do
    case "$arg" in
        --require-running)
            REQUIRE_RUNNING=1
            ;;
        *)
            echo "Argumento desconocido: $arg" >&2
            exit 2
            ;;
    esac
done

mkdir -p "${BACKUP_DIR}"
LOG_FILE="${BACKUP_DIR}/backup.log"
HISTORY_FILE="${BACKUP_DIR}/backup_history.jsonl"
LOCK_FILE="${BACKUP_DIR}/.backup.lock"

START_EPOCH="$(date +%s)"
TEMP_DUMP=""
TEMP_GNUPGHOME=""

log_msg() {
    local level="$1"
    local msg="$2"
    printf '[%s] [%s] %s\n' "$(date -Iseconds)" "${level}" "${msg}" | tee -a "${LOG_FILE}" >&2
}

record_history() {
    local status="$1"
    local filename="$2"
    local size_bytes="$3"
    local remote="$4"
    local msg="$5"
    local end_epoch
    end_epoch="$(date +%s)"
    local duration=$((end_epoch - START_EPOCH))

    if [ -n "${PYTHON_BIN}" ]; then
        "${PYTHON_BIN}" - "${HISTORY_FILE}" "${status}" "${filename}" "${size_bytes}" "${remote}" "${duration}" "${msg}" <<'PY'
import json
import sys
from datetime import datetime, timezone

history_path, status, filename, size_raw, remote, dur_raw, message = sys.argv[1:8]
entry = {
    "timestamp": datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds"),
    "status": status,
    "filename": filename or None,
    "size_bytes": int(size_raw) if size_raw.isdigit() else 0,
    "remote": remote or None,
    "duration_seconds": int(dur_raw) if dur_raw.isdigit() else 0,
    "message": message,
}
with open(history_path, "a", encoding="utf-8") as fh:
    fh.write(json.dumps(entry, ensure_ascii=False) + "\n")
PY
    fi
}

cleanup() {
    if [ -n "${TEMP_DUMP}" ] && [ -f "${TEMP_DUMP}" ]; then
        rm -f "${TEMP_DUMP}"
    fi
    if [ -n "${TEMP_GNUPGHOME}" ] && [ -d "${TEMP_GNUPGHOME}" ]; then
        rm -rf "${TEMP_GNUPGHOME}"
    fi
}
trap cleanup EXIT

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
    log_msg "WARN" "Ya existe otro proceso de respaldo en ejecución."
    record_history "error" "" "0" "" "Ya existe otro proceso de respaldo en ejecución."
    exit 1
fi

# 1. Verificar si PostgreSQL está corriendo
if ! "${PG_CTL}" -D "${PGDATA_DIR}" status >/dev/null 2>&1; then
    if [ "${REQUIRE_RUNNING}" -eq 1 ]; then
        msg="PostgreSQL está detenido en ${PGDATA_DIR}. Inicia la base de datos antes de respaldar."
        log_msg "ERROR" "${msg}"
        record_history "error" "" "0" "" "${msg}"
        exit 1
    else
        msg="PostgreSQL está detenido; respaldo programado omitido."
        log_msg "INFO" "${msg}"
        record_history "skipped" "" "0" "" "${msg}"
        exit 0
    fi
fi

# 2. Cargar configuración
if [ ! -f "${BACKUP_ENV_FILE}" ]; then
    msg="Falta el archivo de configuración ${BACKUP_ENV_FILE}. Copia db/backup.env.example y complétalo."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "" "${msg}"
    exit 1
fi

set -a
# shellcheck disable=SC1090
source "${BACKUP_ENV_FILE}"
set +a
export RCLONE_ASK_PASSWORD=false

PGHOST="${PGHOST:-localhost}"
PGPORT="${PGPORT:-5432}"
PGDATABASE="${PGDATABASE:-ferreteria_beta}"
PGUSER="${PGUSER:-app_admin}"
RETENTION_DAYS_LOCAL="${RETENTION_DAYS_LOCAL:-7}"
MIN_LOCAL_BACKUPS="${MIN_LOCAL_BACKUPS:-3}"
RETENTION_DAYS_CLOUD="${RETENTION_DAYS_CLOUD:-30}"
RCLONE_REMOTE="${RCLONE_REMOTE:-}"
GPG_PASSPHRASE_FILE="${GPG_PASSPHRASE_FILE:-${ROOT_DIR}/db/.gpg_passphrase}"

if [ -z "${PGPASSWORD:-}" ] || [ "${PGPASSWORD}" = "CAMBIAR_POR_CLAVE_ADMIN" ]; then
    msg="PGPASSWORD no está configurado en ${BACKUP_ENV_FILE}."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

if [ ! -s "${GPG_PASSPHRASE_FILE}" ]; then
    msg="Falta o está vacío el archivo de clave GPG: ${GPG_PASSPHRASE_FILE}."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

if [ -z "${RCLONE_REMOTE}" ]; then
    msg="RCLONE_REMOTE no está configurado en ${BACKUP_ENV_FILE}."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "" "${msg}"
    exit 1
fi

if ! command -v gpg >/dev/null 2>&1; then
    msg="gpg no está instalado en el sistema."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

if ! command -v rclone >/dev/null 2>&1; then
    msg="rclone no está instalado en el sistema. Instálalo y ejecuta 'rclone config'."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

REMOTE_NAME="${RCLONE_REMOTE%%:*}:"
if ! rclone listremotes | grep -Fxq "${REMOTE_NAME}"; then
    msg="El remoto rclone '${REMOTE_NAME}' no está configurado. Ejecuta 'rclone config'."
    log_msg "ERROR" "${msg}"
    record_history "error" "" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

# 3. Generar volcado con pg_dump
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BASE_NAME="${PGDATABASE}_${TIMESTAMP}.dump"
TEMP_DUMP="${BACKUP_DIR}/.${BASE_NAME}.tmp"
ENC_NAME="${BASE_NAME}.gpg"
ENC_FILE="${BACKUP_DIR}/${ENC_NAME}"

log_msg "INFO" "Iniciando respaldo de ${PGDATABASE} en ${PGHOST}:${PGPORT}..."
export PGPASSWORD
if ! "${PG_DUMP}" -h "${PGHOST}" -p "${PGPORT}" -U "${PGUSER}" -d "${PGDATABASE}" -Fc --no-owner --no-privileges -f "${TEMP_DUMP}" >>"${LOG_FILE}" 2>&1; then
    msg="Falló pg_dump sobre la base de datos ${PGDATABASE}."
    log_msg "ERROR" "${msg}"
    record_history "error" "${ENC_NAME}" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

# 4. Cifrar con GPG (AES-256) usando homedir efímero y borrar temporal sin cifrar
TEMP_GNUPGHOME="$(mktemp -d "${BACKUP_DIR}/.gnupg.XXXXXX")"
chmod 700 "${TEMP_GNUPGHOME}"
if ! gpg --homedir "${TEMP_GNUPGHOME}" --batch --yes --pinentry-mode loopback --passphrase-file "${GPG_PASSPHRASE_FILE}" --cipher-algo AES256 -c -o "${ENC_FILE}" "${TEMP_DUMP}" >>"${LOG_FILE}" 2>&1; then
    msg="Falló el cifrado GPG de ${BASE_NAME}."
    log_msg "ERROR" "${msg}"
    rm -f "${ENC_FILE}"
    record_history "error" "${ENC_NAME}" "0" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi
rm -rf "${TEMP_GNUPGHOME}"
TEMP_GNUPGHOME=""
rm -f "${TEMP_DUMP}"
TEMP_DUMP=""
chmod 600 "${ENC_FILE}"
SIZE_BYTES="$(wc -c < "${ENC_FILE}" | tr -d '[:space:]')"

# 5. Subir a la nube con rclone y verificar
log_msg "INFO" "Subiendo ${ENC_NAME} (${SIZE_BYTES} bytes) a ${RCLONE_REMOTE}/..."
if ! rclone copy "${ENC_FILE}" "${RCLONE_REMOTE}/" --transfers 1 --checkers 2 >>"${LOG_FILE}" 2>&1; then
    msg="Respaldo cifrado creado localmente (${ENC_NAME}), pero falló la subida a ${RCLONE_REMOTE}."
    log_msg "ERROR" "${msg}"
    record_history "error" "${ENC_NAME}" "${SIZE_BYTES}" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

if ! rclone lsf "${RCLONE_REMOTE}/${ENC_NAME}" 2>>"${LOG_FILE}" | grep -Fxq "${ENC_NAME}"; then
    msg="No se pudo verificar ${ENC_NAME} en ${RCLONE_REMOTE} después de subir."
    log_msg "ERROR" "${msg}"
    record_history "error" "${ENC_NAME}" "${SIZE_BYTES}" "${RCLONE_REMOTE}" "${msg}"
    exit 1
fi

# 6. Rotación local (conserva siempre al menos MIN_LOCAL_BACKUPS copias recientes)
REMOVED_LOCAL=0
if [ -n "${PYTHON_BIN}" ]; then
    REMOVED_LOCAL="$(PYTHONPATH="${ROOT_DIR}" "${PYTHON_BIN}" -c "from pathlib import Path; import sys; from utils.respaldo import rotar_respaldos_locales; print(rotar_respaldos_locales(Path(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])))" "${BACKUP_DIR}" "${RETENTION_DAYS_LOCAL}" "${MIN_LOCAL_BACKUPS}")"
fi

# 7. Rotación en la nube
if ! rclone delete "${RCLONE_REMOTE}" --include "*.dump.gpg" --min-age "${RETENTION_DAYS_CLOUD}d" >>"${LOG_FILE}" 2>&1; then
    log_msg "WARN" "El respaldo subió correctamente, pero falló la rotación en la nube (${RCLONE_REMOTE})."
fi

msg="Respaldo cifrado y subido correctamente (${ENC_NAME}, ${SIZE_BYTES} bytes, rotados locales: ${REMOVED_LOCAL})."
log_msg "INFO" "${msg}"
record_history "success" "${ENC_NAME}" "${SIZE_BYTES}" "${RCLONE_REMOTE}" "${msg}"
