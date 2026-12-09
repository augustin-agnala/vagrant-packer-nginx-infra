#!/usr/bin/env bash
# Serveur web Apache + PHP sur le port 8080, joignable seulement depuis le proxy.
# Variables : WEB_IP, WEB_NAME, PROXY_IP, DB_IP, DB_NAME, DB_APP_USER, DB_APP_PASSWORD
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
: "${WEB_IP:?}" "${WEB_NAME:?}" "${PROXY_IP:?}" "${DB_IP:?}" "${DB_NAME:?}" "${DB_APP_USER:?}" "${DB_APP_PASSWORD:?}"

apt-get install -y -qq apache2 libapache2-mod-php php-mysql php-mbstring php-intl >/dev/null

DOCROOT=/srv/www/app
install -d -m 0755 "${DOCROOT}"
rsync -a --delete /vagrant/app/public/ "${DOCROOT}/"

# Ports : l'application sur 8080 (adresse privée), plus rien sur 80
cat > /etc/apache2/ports.conf <<PORTS
Listen ${WEB_IP}:8080
PORTS

# Identifiants transmis à PHP par l'environnement Apache, fichier lisible par root seul
install -m 0600 /dev/null /etc/apache2/app-env.conf
cat > /etc/apache2/app-env.conf <<ENVCONF
SetEnv DB_HOST ${DB_IP}
SetEnv DB_NAME ${DB_NAME}
SetEnv DB_USER ${DB_APP_USER}
SetEnv DB_PASS ${DB_APP_PASSWORD}
SetEnv NODE_NAME ${WEB_NAME}
ENVCONF

cat > /etc/apache2/sites-available/app.conf <<SITE
<VirtualHost ${WEB_IP}:8080>
    DocumentRoot ${DOCROOT}
    Include /etc/apache2/app-env.conf
    <Directory ${DOCROOT}>
        AllowOverride None
        Require all granted
    </Directory>
    # Adresse réelle du client transmise par le proxy
    RemoteIPHeader X-Forwarded-For
    RemoteIPInternalProxy ${PROXY_IP}
    ErrorLog \${APACHE_LOG_DIR}/app-error.log
    CustomLog \${APACHE_LOG_DIR}/app-access.log combined
</VirtualHost>
SITE

a2enmod -q remoteip >/dev/null
a2dissite -q 000-default >/dev/null || true
a2ensite -q app >/dev/null
sed -i 's/^ServerTokens .*/ServerTokens Prod/; s/^ServerSignature .*/ServerSignature Off/' /etc/apache2/conf-available/security.conf
apache2ctl configtest
systemctl reload-or-restart apache2

ufw allow from "${PROXY_IP}" to any port 8080 proto tcp >/dev/null
echo "[${WEB_NAME}] Apache prêt sur ${WEB_IP}:8080"
