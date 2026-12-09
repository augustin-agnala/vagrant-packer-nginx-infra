#!/usr/bin/env bash
# Base commune à toutes les VM. Rejouable sans effet de bord (vagrant provision).
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update -qq
apt-get install -y -qq ufw unattended-upgrades >/dev/null
timedatectl set-timezone Europe/Paris

# Pare-feu : tout refuser en entrée sauf SSH (Vagrant) ; chaque rôle ouvre ses ports
ufw --force default deny incoming >/dev/null
ufw --force default allow outgoing >/dev/null
ufw allow 22/tcp >/dev/null
ufw --force enable >/dev/null
