#!/usr/bin/env bash
# Restaure une sauvegarde sur la VM db (à lancer en root sur db) :
#   sudo /vagrant/provision/restore.sh /vagrant/backups/appdb-AAAAMMJJ-HHMMSS.sql.gz
set -euo pipefail
file="${1:?fichier de sauvegarde .sql.gz}"
DB_NAME="${DB_NAME:-$(basename "$file" | sed 's/-[0-9]\{8\}-[0-9]\{6\}\.sql\.gz$//')}"

[[ -f "${file}.sha256" ]] && sha256sum -c "${file}.sha256"
gzip -t "$file"
mysql -e "CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`"
gunzip -c "$file" | mysql "${DB_NAME}"
echo "base ${DB_NAME} restaurée depuis ${file}"
