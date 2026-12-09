#!/usr/bin/env bash
# =============================================================================
# CloudNova - Instal·lació de la setmana 3 (Linux): gestió d'usuaris
# Executar com a root des de l'arrel de la carpeta linux/:
#     sudo bash setup/setup_setmana3.sh
# =============================================================================
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Cal executar-lo amb sudo."; exit 1; }
cd "$(dirname "$0")/.."

# 1. Script: només root el pot llegir, modificar i executar
install -d -o root -g root -m 755 /opt/cloudnova/scripts
install -o root -g root -m 700 scripts/gestio_usuaris.sh /opt/cloudnova/scripts/
echo "[OK] Script a /opt/cloudnova/scripts/gestio_usuaris.sh (700 root)"

# 2. Llista oficial d'empleats: només root (conté noms de persones)
install -d -o root -g root -m 755 /etc/cloudnova
[[ -f /etc/cloudnova/empleats.csv ]] || install -o root -g root -m 600 config/empleats.csv /etc/cloudnova/empleats.csv
echo "[OK] Llista d'empleats a /etc/cloudnova/empleats.csv (600 root)"

# 3. Carpetes: departaments, credencials temporals i arxiu de baixes
install -d -o root -g root -m 755 /srv/cloudnova /srv/cloudnova/departaments
install -d -o root -g root -m 700 /root/cloudnova-credencials /var/backups/cloudnova-baixes
install -d -o root -g adm  -m 750 /var/log/cloudnova-usuaris
touch /var/log/cloudnova-usuaris/usuaris.log; chmod 640 /var/log/cloudnova-usuaris/usuaris.log
echo "[OK] Carpetes i log a /var/log/cloudnova-usuaris"

# 4. Sincronització diària (07:00)
install -o root -g root -m 644 systemd/cloudnova-usuaris.service /etc/systemd/system/
install -o root -g root -m 644 systemd/cloudnova-usuaris.timer   /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now cloudnova-usuaris.timer
echo "[OK] Timer cloudnova-usuaris.timer actiu (cada dia a les 07:00)"

# 5. Primera sincronització: crea els empleats de la llista
echo
/opt/cloudnova/scripts/gestio_usuaris.sh sync
