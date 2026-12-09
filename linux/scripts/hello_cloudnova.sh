#!/usr/bin/env bash
# =============================================================================
# CloudNova - Setmana 1: tasca de prova "Hello CloudNova!"
# Escriu una línia al log cada vegada que s'executa.
# L'executen el cron i el timer de systemd cada 5 minuts, amb l'usuari de
# servei svc-cloudnova (mai root).
#
# Ús: hello_cloudnova.sh [origen]     origen = cron | systemd | manual
# =============================================================================
set -euo pipefail

ORIGEN="${1:-manual}"
LOG_FILE="/var/log/cloudnova/hello.log"

echo "$(date '+%Y-%m-%d %H:%M:%S') [${ORIGEN}] [$(id -un)@$(hostname)] Hello CloudNova!" >> "${LOG_FILE}"
