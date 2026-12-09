#!/usr/bin/env bash
# =============================================================================
# CloudNova - Instal·lació de la setmana 1 (Linux)
# Executar com a root des de l'arrel de la carpeta linux/:
#     sudo bash setup/setup_setmana1.sh
# =============================================================================
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Cal executar-lo amb sudo."; exit 1; }
cd "$(dirname "$0")/.."

SVC=svc-cloudnova

# 1. Usuari de servei: de sistema, sense home ni shell (no pot iniciar sessió)
if ! id "$SVC" &>/dev/null; then
    useradd --system --no-create-home --shell /usr/sbin/nologin \
            --comment "CloudNova - tasques automatiques" "$SVC"
    echo "[OK] Usuari $SVC creat"
fi

# 2. Scripts: propietat de root, el servei només els pot llegir i executar
install -d -o root -g root -m 755 /opt/cloudnova /opt/cloudnova/scripts
install -o root -g root -m 755 scripts/hello_cloudnova.sh /opt/cloudnova/scripts/
echo "[OK] Script a /opt/cloudnova/scripts"

# 3. Logs: només hi escriu el servei; la resta d'usuaris no els poden llegir
install -d -o "$SVC" -g "$SVC" -m 750 /var/log/cloudnova
touch /var/log/cloudnova/hello.log
chown "$SVC:$SVC" /var/log/cloudnova/hello.log
chmod 640 /var/log/cloudnova/hello.log
install -o root -g root -m 644 config/logrotate-cloudnova /etc/logrotate.d/cloudnova
echo "[OK] Logs a /var/log/cloudnova (rotació setmanal)"

# 4. cron
install -o root -g root -m 644 cron/hello-cloudnova /etc/cron.d/hello-cloudnova
echo "[OK] cron: /etc/cron.d/hello-cloudnova"

# 5. systemd
install -o root -g root -m 644 systemd/hello-cloudnova.service /etc/systemd/system/
install -o root -g root -m 644 systemd/hello-cloudnova.timer   /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now hello-cloudnova.timer
echo "[OK] systemd: hello-cloudnova.timer actiu"

# 6. Prova immediata (sense esperar 5 minuts)
sudo -u "$SVC" /opt/cloudnova/scripts/hello_cloudnova.sh manual
echo
echo "Darreres línies del log:"
tail -n 3 /var/log/cloudnova/hello.log
