#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PGDATA_DIR="${ROOT_DIR}/.pgdata"
PG_CTL="/usr/lib64/postgresql-18/bin/pg_ctl"

if "${PG_CTL}" -D "${PGDATA_DIR}" status >/dev/null 2>&1; then
    "${PG_CTL}" -D "${PGDATA_DIR}" stop
else
    echo "PostgreSQL no está corriendo en ${PGDATA_DIR}."
fi
