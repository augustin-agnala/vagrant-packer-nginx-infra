#!/usr/bin/env bash
# Additions invité VirtualBox (dossiers partagés), puis retrait des outils de compilation.
set -euo pipefail
ISO=/home/vagrant/VBoxGuestAdditions.iso
[[ -f "$ISO" ]] || { echo "pas d'ISO des additions, étape ignorée"; exit 0; }
mount -o loop "$ISO" /mnt
/mnt/VBoxLinuxAdditions.run --nox11 || true
umount /mnt
rm -f "$ISO"
modinfo vboxsf >/dev/null || { echo "module vboxsf absent : échec des additions" >&2; exit 1; }
