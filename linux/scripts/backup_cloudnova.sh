#!/usr/bin/env bash
# =============================================================================
# CloudNova - Setmana 2: còpia de seguretat diària cap a GitHub (opció A)
#
# 1. Comprimeix /srv/cloudnova/dades en un .tar.gz amb data i hora.
# 2. Calcula el checksum SHA-256 per poder comprovar-ne la integritat.
# 3. El desa al repositori privat cloudnova-backups (carpeta linux/),
#    esborra les còpies més antigues (retenció) i fa commit + push.
#
# S'executa cada dia amb l'usuari svc-backup (sense shell ni sudo).
# L'accés a GitHub és amb una deploy key que només pot escriure en aquest
# repositori.
# =============================================================================
set -euo pipefail

ORIGEN="/srv/cloudnova/dades"
BASE="/var/lib/cloudnova-backup"
REPO_DIR="${BASE}/repo"
REMOT="git@github.com:ivancens/cloudnova-backups.git"
SUBDIR="linux"
RETENCIO=7
LOG="/var/log/cloudnova-backup/backup.log"

export GIT_SSH_COMMAND="ssh -i ${BASE}/.ssh/id_ed25519 -o IdentitiesOnly=yes \
 -o UserKnownHostsFile=${BASE}/.ssh/known_hosts -o StrictHostKeyChecking=yes"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') [$1] ${*:2}" >> "${LOG}"; }

# Si alguna ordre falla: es registra al log i al syslog (avís per a l'administrador)
error() {
    log ERROR "La còpia ha fallat a la línia $1"
    logger -p user.err -t cloudnova-backup "ERROR: la còpia de seguretat ha fallat (línia $1)"
}
trap 'error $LINENO' ERR

log INFO "Inici de la còpia de ${ORIGEN}"

# Quan la còpia es recupera en arrencar (Persistent=true), la xarxa pot no estar
# a punt encara: s'espera fins a 5 minuts que GitHub respongui.
for intent in {1..10}; do
    git ls-remote -q "${REMOT}" HEAD >/dev/null 2>&1 && break
    if [[ ${intent} -eq 10 ]]; then
        log ERROR "Sense connexió amb GitHub després de 5 minuts"
        logger -p user.err -t cloudnova-backup "ERROR: sense connexió amb GitHub"
        exit 1
    fi
    log INFO "GitHub encara no respon (intent ${intent}/10), es torna a provar en 30 s"
    sleep 30
done

# Primera execució: es clona el repositori de còpies
if [[ ! -d "${REPO_DIR}/.git" ]]; then
    git clone -q "${REMOT}" "${REPO_DIR}"
    git -C "${REPO_DIR}" config user.name  "svc-backup (ivans2-srv)"
    git -C "${REPO_DIR}" config user.email "svc-backup@ivans2-srv.local"
    log INFO "Repositori clonat a ${REPO_DIR}"
fi

cd "${REPO_DIR}"
git pull -q --rebase

# 1-2. Còpia comprimida + checksum
DATA="$(date '+%Y-%m-%d_%H%M')"
NOM="backup_ivans2-srv_${DATA}.tar.gz"
mkdir -p "${SUBDIR}"
tar -czf "${SUBDIR}/${NOM}" -C "$(dirname "${ORIGEN}")" "$(basename "${ORIGEN}")"
( cd "${SUBDIR}" && sha256sum "${NOM}" > "${NOM}.sha256" )
MIDA="$(du -h "${SUBDIR}/${NOM}" | cut -f1)"
FITXERS="$(tar -tzf "${SUBDIR}/${NOM}" | grep -vc '/$' || true)"

# 3. Retenció: només es guarden les últimes ${RETENCIO} còpies
ls -1t "${SUBDIR}"/backup_*.tar.gz | tail -n +$((RETENCIO + 1)) | while read -r VELL; do
    git rm -q --ignore-unmatch "${VELL}" "${VELL}.sha256"
    log INFO "Retenció: esborrada ${VELL##*/}"
done

git add "${SUBDIR}"
git commit -q -m "Còpia ivans2-srv ${DATA} (${FITXERS} fitxers, ${MIDA})"
git push -q || { git pull -q --rebase && git push -q; }

log OK "${NOM} (${FITXERS} fitxers, ${MIDA}) pujada a GitHub - commit $(git rev-parse --short HEAD)"
