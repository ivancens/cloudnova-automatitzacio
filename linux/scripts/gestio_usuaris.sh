#!/usr/bin/env bash
# =============================================================================
# CloudNova - Setmana 3: gestió automatitzada de comptes d'usuari (Linux)
#
#   gestio_usuaris.sh alta <usuari> "<Nom Cognom>" <departament>
#   gestio_usuaris.sh bloqueig <usuari>
#   gestio_usuaris.sh desbloqueig <usuari>
#   gestio_usuaris.sh baixa <usuari>
#   gestio_usuaris.sh sync [fitxer.csv]     (per defecte /etc/cloudnova/empleats.csv)
#
# El mode "sync" llegeix la llista oficial d'empleats (usuari;nom;departament;estat)
# i deixa el sistema igual que la llista: estat = actiu | bloquejat | baixa.
# El fa servir el timer diari cloudnova-usuaris.timer.
#
# Seguretat: només toca comptes del grup "cloudnova-empleats" (mai usuaris del
# sistema), valida els noms, i registra cada acció al log i al syslog.
# =============================================================================
set -euo pipefail
umask 077

GRUP_BASE="cloudnova-empleats"
DEPTS_DIR="/srv/cloudnova/departaments"
CRED_DIR="/root/cloudnova-credencials"
BAIXES_DIR="/var/backups/cloudnova-baixes"
LOG="/var/log/cloudnova-usuaris/usuaris.log"
CSV_DEFECTE="/etc/cloudnova/empleats.csv"

[[ $EUID -eq 0 ]] || { echo "Cal executar-lo com a root (sudo)."; exit 1; }

log() {
    local nivell="$1"; shift
    echo "$(date '+%Y-%m-%d %H:%M:%S') [${nivell}] [${SUDO_USER:-root}] $*" >> "$LOG"
    # Notificació: queda també al syslog (auth), on la pot recollir el monitoratge
    logger -p "auth.$( [[ $nivell == ERROR ]] && echo err || echo notice )" -t cloudnova-usuaris "$*"
    echo "[$nivell] $*"
}

valida_usuari() { [[ "$1" =~ ^[a-z][a-z0-9._-]{2,30}$ ]] || { log ERROR "Nom d'usuari no vàlid: '$1'"; return 1; }; }
valida_dept()   { [[ "$1" =~ ^[a-z]{2,20}$ ]]            || { log ERROR "Departament no vàlid: '$1'"; return 1; }; }
existeix()      { id "$1" &>/dev/null; }
es_empleat()    { id -nG "$1" 2>/dev/null | tr ' ' '\n' | grep -qx "$GRUP_BASE"; }

protegeix() {
    # Barrera de seguretat: no es gestiona cap compte que no sigui d'un empleat
    existeix "$1" || { log ERROR "L'usuari '$1' no existeix"; return 1; }
    es_empleat "$1" || { log ERROR "'$1' no és un compte d'empleat de CloudNova: no es toca"; return 1; }
}

alta() {
    local u="$1" nom="$2" dept="$3"
    valida_usuari "$u" && valida_dept "$dept" || return 1
    if existeix "$u"; then log INFO "Alta: '$u' ja existeix, no es fa res"; return 0; fi

    getent group "$GRUP_BASE"         >/dev/null || groupadd "$GRUP_BASE"
    getent group "cloudnova-${dept}"  >/dev/null || groupadd "cloudnova-${dept}"

    # Compte amb directori personal privat (700) i grups del departament
    useradd -m -s /bin/bash -c "$nom" -g "cloudnova-${dept}" -G "$GRUP_BASE" "$u"
    chmod 700 "/home/$u"

    # Carpeta compartida del departament: només hi entren els seus membres (setgid)
    install -d -o root -g "cloudnova-${dept}" -m 2770 "${DEPTS_DIR}/${dept}"

    # Contrasenya temporal aleatòria: s'ha de canviar en el primer inici de sessió
    local pass; pass="$(openssl rand -base64 12)"
    echo "${u}:${pass}" | chpasswd
    chage -d 0 -M 90 -W 7 "$u"
    install -d -m 700 "$CRED_DIR"
    printf "usuari: %s\ncontrasenya temporal: %s\ndata: %s\n" "$u" "$pass" "$(date '+%F %T')" > "${CRED_DIR}/${u}.txt"
    chmod 600 "${CRED_DIR}/${u}.txt"

    log OK "Alta de '$u' ($nom) al departament '$dept'. Credencials a ${CRED_DIR}/${u}.txt"
}

bloqueig() {
    local u="$1"; valida_usuari "$u" && protegeix "$u" || return 1
    if passwd -S "$u" | awk '{exit !($2=="L")}'; then log INFO "'$u' ja estava bloquejat"; return 0; fi
    usermod -L -e 1 "$u"                 # contrasenya bloquejada i compte caducat
    pkill -KILL -u "$u" 2>/dev/null || true   # tanca les sessions obertes
    log OK "Bloqueig de '$u': no pot iniciar sessió"
}

desbloqueig() {
    local u="$1"; valida_usuari "$u" && protegeix "$u" || return 1
    if ! passwd -S "$u" | awk '{exit !($2=="L")}'; then return 0; fi
    usermod -U -e "" "$u"
    log OK "Desbloqueig de '$u'"
}

baixa() {
    local u="$1"; valida_usuari "$u" && protegeix "$u" || return 1
    usermod -L -e 1 "$u"
    pkill -KILL -u "$u" 2>/dev/null || true
    # Abans d'esborrar, s'arxiva el directori personal (només el pot llegir root)
    install -d -m 700 "$BAIXES_DIR"
    local arxiu="${BAIXES_DIR}/${u}_$(date '+%F_%H%M').tar.gz"
    tar -czf "$arxiu" -C /home "$u"
    chmod 600 "$arxiu"
    userdel -r "$u" 2>/dev/null || true
    existeix "$u" && { log ERROR "No s'ha pogut esborrar '$u'"; return 1; }
    rm -f "${CRED_DIR}/${u}.txt"
    log OK "Baixa de '$u': compte esborrat, directori arxivat a $arxiu"
}

sync() {
    local csv="${1:-$CSV_DEFECTE}"
    [[ -r "$csv" ]] || { log ERROR "No es pot llegir $csv"; return 1; }
    log INFO "Sincronització amb $csv"
    local errors=0
    while IFS=';' read -r u nom dept estat; do
        [[ -z "$u" || "$u" == "usuari" || "$u" == \#* ]] && continue
        estat="${estat//$'\r'/}"
        case "$estat" in
            actiu)     if existeix "$u"; then desbloqueig "$u" || errors=$((errors+1)); else alta "$u" "$nom" "$dept" || errors=$((errors+1)); fi ;;
            bloquejat) if existeix "$u"; then bloqueig "$u" || errors=$((errors+1)); else log INFO "'$u' bloquejat però no existeix"; fi ;;
            baixa)     if existeix "$u"; then baixa "$u" || errors=$((errors+1)); fi ;;
            *)         log ERROR "Estat desconegut per a '$u': '$estat'"; errors=$((errors+1)) ;;
        esac
    done < "$csv"
    log INFO "Sincronització acabada ($errors errors)"
    return $(( errors > 0 ))
}

case "${1:-}" in
    alta)        [[ $# -eq 4 ]] || { echo "Ús: $0 alta <usuari> \"<Nom>\" <departament>"; exit 1; }; alta "$2" "$3" "$4" ;;
    bloqueig)    bloqueig "${2:?Cal indicar un usuari}" ;;
    desbloqueig) desbloqueig "${2:?Cal indicar un usuari}" ;;
    baixa)       baixa "${2:?Cal indicar un usuari}" ;;
    sync)        sync "${2:-}" ;;
    *) sed -n '4,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
