#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYSTEMD_SRC_DIR="${ROOT_DIR}/db/systemd"
SYSTEMD_USER_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/systemd/user"
BACKUP_ENV_FILE="${ROOT_DIR}/db/backup.env"

BACKUP_SCHEDULE="*-*-* 22:00:00"
if [ -f "${BACKUP_ENV_FILE}" ]; then
    set -a
    # shellcheck disable=SC1090
    source "${BACKUP_ENV_FILE}"
    set +a
    BACKUP_SCHEDULE="${BACKUP_SCHEDULE:-*-*-* 22:00:00}"
fi

mkdir -p "${SYSTEMD_USER_DIR}"

sed "s|/home/m/Projects/KAI|${ROOT_DIR}|g" "${SYSTEMD_SRC_DIR}/kai-backup.service" > "${SYSTEMD_USER_DIR}/kai-backup.service"
sed "s|^OnCalendar=.*|OnCalendar=${BACKUP_SCHEDULE}|" "${SYSTEMD_SRC_DIR}/kai-backup.timer" > "${SYSTEMD_USER_DIR}/kai-backup.timer"

systemctl --user daemon-reload
systemctl --user enable --now kai-backup.timer

echo "Temporizador instalado y activo en ${SYSTEMD_USER_DIR}:"
systemctl --user list-timers kai-backup.timer --no-pager
