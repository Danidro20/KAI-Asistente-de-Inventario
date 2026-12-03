# Guía de Configuración y Restauración de Respaldos

## 1. Configuración inicial (una sola vez)

1. Instala `rclone` en Gentoo (si aún no lo tienes):
   ```bash
   sudo emerge --ask net-misc/rclone
   ```
2. Vincula tu nube (Google Drive, OneDrive, Dropbox, S3, etc.):
   ```bash
   rclone config
   ```
   Por ejemplo, crea un remoto llamado `gdrive`.
3. Crea el archivo de contraseña GPG (guárdala también en un gestor de contraseñas externo):
   ```bash
   printf '%s\n' 'TU_CONTRASEÑA_FUERTE_DE_CIFRADO' > db/.gpg_passphrase
   chmod 600 db/.gpg_passphrase
   ```
4. Crea `db/backup.env` desde la plantilla y completa `PGPASSWORD` y `RCLONE_REMOTE`:
   ```bash
   cp db/backup.env.example db/backup.env
   chmod 600 db/backup.env
   ```
5. Instala y activa el temporizador diario de `systemd`:
   ```bash
   bash db/instalar_timer_backup.sh
   ```

---

## 2. Cómo restaurar un respaldo

1. Asegúrate de que PostgreSQL esté corriendo:
   ```bash
   bash db/iniciar_bd.sh
   ```
2. Si el archivo no está en `backups/`, descárgalo desde la nube:
   ```bash
   rclone lsf gdrive:KAI-backups
   rclone copy gdrive:KAI-backups/ferreteria_beta_YYYYMMDD_HHMMSS.dump.gpg ./backups/
   ```
3. Descifra el respaldo a un archivo temporal (te pedirá la contraseña GPG):
   ```bash
   gpg -d -o /tmp/restore.dump backups/ferreteria_beta_YYYYMMDD_HHMMSS.dump.gpg
   ```
4. Verifica el contenido antes de restaurar (opcional):
   ```bash
   /usr/lib64/postgresql-18/bin/pg_restore --list /tmp/restore.dump | head -n 30
   ```
5. Restaura sobre `ferreteria_beta` (detén antes Streamlit para evitar conexiones activas):
   ```bash
   /usr/lib64/postgresql-18/bin/pg_restore \
     -h localhost -p 5432 -U app_admin -d ferreteria_beta \
     --clean --if-exists --no-owner --no-privileges \
     /tmp/restore.dump
   ```
6. Elimina el archivo temporal sin cifrar:
   ```bash
   rm -f /tmp/restore.dump
   ```
