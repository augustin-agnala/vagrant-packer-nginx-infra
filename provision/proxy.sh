#!/usr/bin/env bash
# Reverse proxy Nginx : terminaison TLS, redirection HTTP vers HTTPS, répartition sur les web.
# Variables : WEB_IPS, APP_FQDN. Certificats attendus dans /vagrant/tls/out (tls/gen-certs.sh).
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
: "${WEB_IPS:?}" "${APP_FQDN:?}"

CERT_SRC=/vagrant/tls/out
[[ -f "${CERT_SRC}/${APP_FQDN}.crt" && -f "${CERT_SRC}/${APP_FQDN}.key" ]] \
    || { echo "certificat absent : lancer ./tls/gen-certs.sh sur l'hôte" >&2; exit 1; }

apt-get install -y -qq nginx >/dev/null

install -d -m 0755 /etc/nginx/tls
install -m 0644 "${CERT_SRC}/${APP_FQDN}.crt" /etc/nginx/tls/app.crt
install -m 0600 "${CERT_SRC}/${APP_FQDN}.key" /etc/nginx/tls/app.key
[[ -f /etc/nginx/tls/dhparam.pem ]] || openssl dhparam -out /etc/nginx/tls/dhparam.pem 2048 2>/dev/null

# Liste des serveurs web générée depuis WEB_IPS
upstreams=""
for ip in ${WEB_IPS}; do
    upstreams+="    server ${ip}:8080 max_fails=3 fail_timeout=10s;"$'\n'
done

sed -e "s/@APP_FQDN@/${APP_FQDN}/g" /vagrant/nginx/app.conf.tpl \
  | awk -v up="${upstreams}" '{ if ($0 ~ /@UPSTREAMS@/) printf "%s", up; else print }' \
  > /etc/nginx/sites-available/app.conf
install -m 0644 /vagrant/nginx/tls-params.conf /etc/nginx/snippets/tls-params.conf

ln -sf /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/app.conf
rm -f /etc/nginx/sites-enabled/default
sed -i 's/^\s*#\?\s*server_tokens .*/\tserver_tokens off;/' /etc/nginx/nginx.conf

nginx -t
systemctl reload-or-restart nginx

ufw allow 80/tcp >/dev/null
ufw allow 443/tcp >/dev/null
echo "[proxy] https://${APP_FQDN} vers : ${WEB_IPS}"
