#!/usr/bin/env bash
# Allège la box : caches, journaux, outils de compilation, espace libre remis à zéro.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get purge -y -qq build-essential dkms >/dev/null || true
apt-get autoremove -y -qq --purge >/dev/null
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*
find /var/log -type f -exec truncate -s 0 {} +
truncate -s 0 /etc/machine-id
# Zéros sur l'espace libre pour que la compression de la box soit efficace
dd if=/dev/zero of=/EMPTY bs=1M status=none || true
rm -f /EMPTY
sync
