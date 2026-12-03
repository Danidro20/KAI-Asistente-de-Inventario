#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PGDATA_DIR="${ROOT_DIR}/.pgdata"
PGLOG="${PGDATA_DIR}/postgres.log"
PG_CTL="/usr/lib64/postgresql-18/bin/pg_ctl"

if [ ! -d "${PGDATA_DIR}" ]; then
    echo "Error: No existe ${PGDATA_DIR}."
    exit 1
fi

if "${PG_CTL}" -D "${PGDATA_DIR}" status >/dev/null 2>&1; then
    echo "PostgreSQL ya está corriendo en ${PGDATA_DIR}."
else
    "${PG_CTL}" -D "${PGDATA_DIR}" -l "${PGLOG}" start
    echo "PostgreSQL iniciado en localhost:5432 (base de datos: ferreteria_beta)."
fi
