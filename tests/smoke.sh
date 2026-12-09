#!/usr/bin/env bash
# Contrôles de bout en bout depuis l'hôte, une fois le labo démarré (vagrant up).
#   ./tests/smoke.sh
set -euo pipefail
cd "$(dirname "$0")/.."

FQDN="${FQDN:-app.lab.example}"
HTTP_PORT="${HTTP_PORT:-8080}"
HTTPS_PORT="${HTTPS_PORT:-8443}"
CA=tls/out/lab-ca.crt
RESOLVE=(--resolve "${FQDN}:${HTTPS_PORT}:127.0.0.1" --resolve "${FQDN}:${HTTP_PORT}:127.0.0.1")
fail=0
check() { if "$@"; then echo "OK   $desc"; else echo "ÉCHEC $desc"; fail=1; fi; }

desc="HTTP redirigé vers HTTPS (301)"
check test "$(curl -s -o /dev/null -w '%{http_code}' "${RESOLVE[@]}" "http://${FQDN}:${HTTP_PORT}/")" = 301

desc="HTTPS valide avec l'autorité du labo"
check curl -fsS --cacert "$CA" "${RESOLVE[@]}" -o /dev/null "https://${FQDN}:${HTTPS_PORT}/proxy-health"

desc="TLS 1.1 refusé"
check bash -c "! curl -fsS --cacert '$CA' --tls-max 1.1 ${RESOLVE[*]} -o /dev/null 'https://${FQDN}:${HTTPS_PORT}/' 2>/dev/null"

desc="en-tête HSTS présent"
check bash -c "curl -fsSI --cacert '$CA' ${RESOLVE[*]} 'https://${FQDN}:${HTTPS_PORT}/' | grep -qi '^strict-transport-security'"

desc="base joignable depuis l'application"
check bash -c "curl -fsS --cacert '$CA' ${RESOLVE[*]} 'https://${FQDN}:${HTTPS_PORT}/' | grep -q 'joignable'"

desc="répartition sur plusieurs serveurs web"
nodes=$(for _ in 1 2 3 4 5 6; do
    curl -fsS --cacert "$CA" "${RESOLVE[@]}" "https://${FQDN}:${HTTPS_PORT}/" | grep -o 'web[0-9]' | head -1
done | sort -u | wc -l)
check test "$nodes" -ge 2

desc="base fermée au proxy (seuls les serveurs web y accèdent)"
check bash -c "! vagrant ssh proxy -c 'timeout 3 bash -c \"</dev/tcp/10.30.0.30/3306\"' >/dev/null 2>&1"

exit "$fail"
