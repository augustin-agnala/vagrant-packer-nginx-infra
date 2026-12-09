#!/usr/bin/env bash
# Génère, sur l'hôte, une petite autorité de certification de labo et le certificat
# du proxy (SAN : nom DNS et adresse du proxy). Rien n'est versionné : tls/out/ est
# ignoré par git. Importer tls/out/lab-ca.crt dans le navigateur pour éviter l'alerte.
#   ./tls/gen-certs.sh [fqdn]
set -euo pipefail
cd "$(dirname "$0")"

FQDN="${1:-$(grep -sE '^APP_FQDN=' ../lab.env | cut -d= -f2 || true)}"
FQDN="${FQDN:-app.lab.example}"
PROXY_IP="${PROXY_IP:-10.30.0.10}"
DAYS="${DAYS:-397}"
OUT=out

umask 077
mkdir -p "${OUT}"

if [[ ! -f "${OUT}/lab-ca.key" ]]; then
    echo "[tls] autorité de labo"
    openssl req -x509 -newkey rsa:4096 -sha256 -days 1825 -nodes \
        -keyout "${OUT}/lab-ca.key" -out "${OUT}/lab-ca.crt" \
        -subj "/O=Lab/CN=Lab Root CA" \
        -addext "basicConstraints=critical,CA:TRUE,pathlen:0" \
        -addext "keyUsage=critical,keyCertSign,cRLSign"
fi

echo "[tls] certificat serveur pour ${FQDN}"
openssl req -newkey rsa:2048 -sha256 -nodes \
    -keyout "${OUT}/${FQDN}.key" -out "${OUT}/${FQDN}.csr" \
    -subj "/O=Lab/CN=${FQDN}"
openssl x509 -req -in "${OUT}/${FQDN}.csr" -sha256 -days "${DAYS}" \
    -CA "${OUT}/lab-ca.crt" -CAkey "${OUT}/lab-ca.key" -CAcreateserial \
    -out "${OUT}/${FQDN}.crt" \
    -extfile <(printf 'basicConstraints=CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:%s,IP:%s\n' "${FQDN}" "${PROXY_IP}")
rm -f "${OUT}/${FQDN}.csr"

# Chaîne servie par Nginx : certificat serveur puis autorité
cat "${OUT}/lab-ca.crt" >> "${OUT}/${FQDN}.crt"
chmod 0644 "${OUT}/${FQDN}.crt" "${OUT}/lab-ca.crt"

openssl verify -CAfile "${OUT}/lab-ca.crt" <(openssl x509 -in "${OUT}/${FQDN}.crt")
openssl x509 -in "${OUT}/${FQDN}.crt" -noout -subject -enddate -ext subjectAltName
