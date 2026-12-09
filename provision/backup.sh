#!/usr/bin/env bash
# Sauvegarde logique de la base (mysqldump, transaction cohérente), compressée,
# vérifiée, avec rétention. Restauration : restore.sh.
set -euo pipefail

DB_NAME="${DB_NAME:?}"
BACKUP_DIR="${BACKUP_DIR:-/vagrant/backups}"
KEEP_DAYS="${KEEP_DAYS:-7}"
CNF="${CNF:-/root/.backup.cnf}"

install -d -m 0750 "${BACKUP_DIR}"
file="${BACKUP_DIR}/${DB_NAME}-$(date +%Y%m%d-%H%M%S).sql.gz"
tmp="${file}.part"

mysqldump --defaults-extra-file="${CNF}" --single-transaction --routines --triggers \
    --no-tablespaces "${DB_NAME}" | gzip -9 > "${tmp}"
gzip -t "${tmp}"
mv "${tmp}" "${file}"
sha256sum "${file}" > "${file}.sha256"

find "${BACKUP_DIR}" -name "${DB_NAME}-*.sql.gz*" -mtime +"${KEEP_DAYS}" -delete
echo "$(date -Is) sauvegarde ${file} ($(du -h "${file}" | cut -f1))"
