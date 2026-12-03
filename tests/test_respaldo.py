"""Pruebas unitarias para el módulo de respaldos."""

import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest
from unittest.mock import patch

from utils.respaldo import (
    ejecutar_respaldo_manual,
    formatear_tamano,
    leer_config_respaldo,
    leer_historial_respaldos,
    listar_respaldos_locales,
    listar_respaldos_nube,
    parsear_salida_rclone_lsf,
    rotar_respaldos_locales,
    seleccionar_archivos_expirados,
)


class TestRespaldo(unittest.TestCase):
    def test_formatear_tamano(self):
        self.assertEqual(formatear_tamano(512), "512 B")
        self.assertEqual(formatear_tamano(2048), "2.00 KB")
        self.assertEqual(formatear_tamano(5 * 1024 * 1024), "5.00 MB")

    def test_leer_config_respaldo(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_path = Path(tmp) / "backup.env"
            env_path.write_text(
                '# comentario\nPGDATABASE=ferreteria_beta\nBACKUP_SCHEDULE="*-*-* 22:00:00"\n',
                encoding="utf-8",
            )
            cfg = leer_config_respaldo(env_path)
            self.assertEqual(cfg["PGDATABASE"], "ferreteria_beta")
            self.assertEqual(cfg["BACKUP_SCHEDULE"], "*-*-* 22:00:00")

    def test_rotacion_respeta_minimo_reciente(self):
        ahora = 1_700_000_000.0
        dia = 86400.0
        archivos = [
            (Path("b1.dump.gpg"), ahora - 10 * dia),
            (Path("b2.dump.gpg"), ahora - 11 * dia),
            (Path("b3.dump.gpg"), ahora - 12 * dia),
            (Path("b4.dump.gpg"), ahora - 13 * dia),
            (Path("b5.dump.gpg"), ahora - 14 * dia),
        ]
        expirados = seleccionar_archivos_expirados(archivos, dias_retencion=7, minimo_conservar=3, ahora=ahora)
        self.assertEqual([p.name for p in expirados], ["b4.dump.gpg", "b5.dump.gpg"])

    def test_rotar_respaldos_locales_en_disco(self):
        with tempfile.TemporaryDirectory() as tmp:
            carpeta = Path(tmp)
            ahora = time.time()
            nombres = ["a.dump.gpg", "b.dump.gpg", "c.dump.gpg", "d.dump.gpg"]
            for idx, nombre in enumerate(nombres):
                ruta = carpeta / nombre
                ruta.write_bytes(b"datos")
                mtime = ahora - ((idx + 10) * 86400)
                os.utime(ruta, (mtime, mtime))
            (carpeta / "ignorar.txt").write_text("mantener", encoding="utf-8")

            eliminados = rotar_respaldos_locales(carpeta, dias_retencion=7, minimo_conservar=2)
            self.assertEqual(eliminados, 2)
            restantes = sorted(p.name for p in carpeta.iterdir())
            self.assertEqual(restantes, ["a.dump.gpg", "b.dump.gpg", "ignorar.txt"])

    def test_leer_historial_y_tolerar_lineas_invalidas(self):
        with tempfile.TemporaryDirectory() as tmp:
            hist = Path(tmp) / "backup_history.jsonl"
            lineas = [
                json.dumps({"timestamp": "t1", "status": "skipped", "message": "detenido"}),
                "{linea_corrupta",
                json.dumps({"timestamp": "t2", "status": "success", "filename": "x.dump.gpg"}),
            ]
            hist.write_text("\n".join(lineas) + "\n", encoding="utf-8")
            registros = leer_historial_respaldos(hist, limite=10)
            self.assertEqual(len(registros), 2)
            self.assertEqual(registros[0]["status"], "success")
            self.assertEqual(registros[1]["status"], "skipped")

    def test_listar_respaldos_locales(self):
        with tempfile.TemporaryDirectory() as tmp:
            carpeta = Path(tmp)
            (carpeta / "ferreteria_beta_1.dump.gpg").write_bytes(b"1234")
            (carpeta / "otro.txt").write_text("no", encoding="utf-8")
            items = listar_respaldos_locales(carpeta)
            self.assertEqual(len(items), 1)
            self.assertEqual(items[0]["archivo"], "ferreteria_beta_1.dump.gpg")
            self.assertEqual(items[0]["tamano_bytes"], 4)

    def test_parsear_salida_rclone_lsf(self):
        salida = (
            "ferreteria_beta_20261201_220000.dump.gpg;1024;2026-12-01 22:00:05\n"
            "ferreteria_beta_20261202_220000.dump.gpg;2048;2026-12-02 22:00:05\n"
        )
        items = parsear_salida_rclone_lsf(salida)
        self.assertEqual(len(items), 2)
        self.assertEqual(items[0]["archivo"], "ferreteria_beta_20261202_220000.dump.gpg")
        self.assertEqual(items[0]["tamano"], "2.00 KB")

    @patch("utils.respaldo.shutil.which", return_value=None)
    def test_listar_respaldos_nube_sin_rclone(self, _mock_which):
        items, err = listar_respaldos_nube("gdrive:KAI-backups")
        self.assertEqual(items, [])
        self.assertIn("rclone", err)

    @patch("utils.respaldo.subprocess.run")
    def test_ejecutar_respaldo_manual_mock(self, mock_run):
        mock_run.return_value = subprocess.CompletedProcess(
            args=["bash"], returncode=0, stdout="ok", stderr=""
        )
        ok, msg = ejecutar_respaldo_manual()
        self.assertTrue(ok)
        self.assertEqual(msg, "ok")


if __name__ == "__main__":
    unittest.main()
