#!/usr/bin/env bash
# MariaDB sur le réseau privé, accessible seulement depuis les serveurs web.
# Variables : DB_IP, WEB_IPS, DB_NAME, DB_APP_USER, DB_APP_PASSWORD, DB_BACKUP_USER, DB_BACKUP_PASSWORD
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
: "${DB_IP:?}" "${WEB_IPS:?}" "${DB_NAME:?}" "${DB_APP_USER:?}" "${DB_APP_PASSWORD:?}"
: "${DB_BACKUP_USER:?}" "${DB_BACKUP_PASSWORD:?}"

apt-get install -y -qq mariadb-server mariadb-client >/dev/null

# Écoute sur l'adresse privée uniquement
cat > /etc/mysql/mariadb.conf.d/60-lab.cnf <<CNF
[mysqld]
bind-address = ${DB_IP}
skip-name-resolve
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
CNF
systemctl restart mariadb

sql_escape() { printf '%s' "$1" | sed "s/'/''/g"; }
app_pw=$(sql_escape "${DB_APP_PASSWORD}")
bkp_pw=$(sql_escape "${DB_BACKUP_PASSWORD}")

# Idempotent : CREATE ... IF NOT EXISTS puis ALTER pour resynchroniser les mots de passe
{
  echo "CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
  for ip in ${WEB_IPS}; do
    echo "CREATE USER IF NOT EXISTS '${DB_APP_USER}'@'${ip}' IDENTIFIED BY '${app_pw}';"
    echo "ALTER USER '${DB_APP_USER}'@'${ip}' IDENTIFIED BY '${app_pw}';"
    echo "GRANT SELECT, INSERT, UPDATE, DELETE ON \`${DB_NAME}\`.* TO '${DB_APP_USER}'@'${ip}';"
  done
  echo "CREATE USER IF NOT EXISTS '${DB_BACKUP_USER}'@'localhost' IDENTIFIED BY '${bkp_pw}';"
  echo "ALTER USER '${DB_BACKUP_USER}'@'localhost' IDENTIFIED BY '${bkp_pw}';"
  echo "GRANT SELECT, SHOW VIEW, TRIGGER, LOCK TABLES, EVENT ON \`${DB_NAME}\`.* TO '${DB_BACKUP_USER}'@'localhost';"
  echo "FLUSH PRIVILEGES;"
} | mysql

# Schéma de démonstration (rejouable)
mysql "${DB_NAME}" < /vagrant/app/schema.sql

# Pare-feu : 3306 seulement depuis les serveurs web
for ip in ${WEB_IPS}; do
    ufw allow from "${ip}" to any port 3306 proto tcp >/dev/null
done

# Sauvegarde quotidienne : identifiants dans un fichier lisible par root seul
install -m 0600 /dev/null /root/.backup.cnf
printf '[client]\nuser=%s\npassword=%s\n' "${DB_BACKUP_USER}" "${DB_BACKUP_PASSWORD}" > /root/.backup.cnf
install -m 0755 /vagrant/provision/backup.sh /usr/local/sbin/db-backup
cat > /etc/cron.d/db-backup <<CRON
# Sauvegarde de ${DB_NAME} chaque nuit à 02:00, vers le dossier partagé avec l'hôte
0 2 * * * root DB_NAME=${DB_NAME} BACKUP_DIR=/vagrant/backups /usr/local/sbin/db-backup >> /var/log/db-backup.log 2>&1
CRON

echo "[db] MariaDB prête sur ${DB_IP}:3306"
