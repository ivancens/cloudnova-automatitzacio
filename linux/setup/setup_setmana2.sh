#!/usr/bin/env bash
# =============================================================================
# CloudNova - Instal·lació de la setmana 2 (Linux): còpia de seguretat diària
# Executar com a root des de l'arrel de la carpeta linux/:
#     sudo bash setup/setup_setmana2.sh
# =============================================================================
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Cal executar-lo amb sudo."; exit 1; }
cd "$(dirname "$0")/.."

SVC=svc-backup
BASE=/var/lib/cloudnova-backup
DADES=/srv/cloudnova/dades

# 1. Usuari de servei per a les còpies: sense shell, amb home privada
if ! id "$SVC" &>/dev/null; then
    useradd --system --create-home --home-dir "$BASE" --shell /usr/sbin/nologin \
            --comment "CloudNova - copies de seguretat" "$SVC"
    echo "[OK] Usuari $SVC creat"
fi
chmod 700 "$BASE"

# 2. Directori que es copia, amb dades d'exemple de l'empresa.
#    El servei de còpies el pot llegir (grup) però no modificar.
install -d -o root -g "$SVC" -m 750 /srv/cloudnova "$DADES"
if [[ -z "$(ls -A "$DADES")" ]]; then
    printf "id;nom;departament;alta\n1;Anna Puig;DevOps;2026-09-01\n2;Marc Soler;Sistemes;2026-10-15\n" > "$DADES/empleats.csv"
    printf "[servidor]\nnom=ivans2-srv\nentorn=produccio\nport=8080\n" > "$DADES/app.conf"
    echo "Informe setmanal de CloudNova - $(date +%F)" > "$DADES/informe.txt"
fi
chown -R root:"$SVC" "$DADES"
find "$DADES" -type f -exec chmod 640 {} +
echo "[OK] Dades a copiar: $DADES"

# 3. Clau SSH (deploy key) i empremta verificada de GitHub
install -d -o "$SVC" -g "$SVC" -m 700 "$BASE/.ssh"
if [[ ! -f "$BASE/.ssh/id_ed25519" ]]; then
    sudo -u "$SVC" ssh-keygen -q -t ed25519 -N "" -C "deploy-ivans2-srv" -f "$BASE/.ssh/id_ed25519"
fi
ssh-keyscan -t ed25519 github.com 2>/dev/null > "$BASE/.ssh/known_hosts"
chown "$SVC:$SVC" "$BASE/.ssh/known_hosts"; chmod 644 "$BASE/.ssh/known_hosts"
echo "[OK] Clau SSH creada. Empremta de github.com (ha de ser SHA256:+DiY3wvvV6TuJJhbpZisF/zLDA0zPMSvHdkr4UvCOqU):"
ssh-keygen -lf "$BASE/.ssh/known_hosts" | awk '{print "     " $2}'

# 4. Script, log i rotació
install -d -o root -g root -m 755 /opt/cloudnova/scripts
install -o root -g root -m 755 scripts/backup_cloudnova.sh /opt/cloudnova/scripts/
install -d -o "$SVC" -g "$SVC" -m 750 /var/log/cloudnova-backup
touch /var/log/cloudnova-backup/backup.log
chown "$SVC:$SVC" /var/log/cloudnova-backup/backup.log; chmod 640 /var/log/cloudnova-backup/backup.log
install -o root -g root -m 644 config/logrotate-cloudnova-backup /etc/logrotate.d/cloudnova-backup
echo "[OK] Script a /opt/cloudnova/scripts i log a /var/log/cloudnova-backup"

# 5. systemd: cada dia a les 02:00 (Persistent=true)
install -o root -g root -m 644 systemd/cloudnova-backup.service /etc/systemd/system/
install -o root -g root -m 644 systemd/cloudnova-backup.timer   /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now cloudnova-backup.timer
echo "[OK] Timer cloudnova-backup.timer actiu"

echo
echo "================ PAS MANUAL ================"
echo "Afegeix aquesta clau a GitHub > cloudnova-backups > Settings > Deploy keys"
echo "(títol: ivans2-srv, marca 'Allow write access'):"
echo
cat "$BASE/.ssh/id_ed25519.pub"
echo
echo "Després, primera còpia de prova:  sudo systemctl start cloudnova-backup.service"
