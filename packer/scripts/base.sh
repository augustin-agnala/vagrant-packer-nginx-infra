#!/usr/bin/env bash
# Paquets communs et réglages de base de la box.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq sudo curl ca-certificates gnupg rsync unzip bzip2 \
    build-essential dkms "linux-headers-$(uname -r)" >/dev/null
# SSH plus rapide au démarrage des VM (pas de résolution inverse)
cat > /etc/ssh/sshd_config.d/10-vagrant.conf <<SSHD
UseDNS no
GSSAPIAuthentication no
SSHD
