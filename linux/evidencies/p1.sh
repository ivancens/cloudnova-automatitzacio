#!/usr/bin/env bash
# Evidencies setmana 1: usuari de servei, permisos i timer
echo "=== Usuari de servei ==="; getent passwd svc-cloudnova
echo; echo "=== Scripts, cron i systemd ==="
ls -l /opt/cloudnova/scripts/ /etc/cron.d/hello-cloudnova /etc/systemd/system/hello-cloudnova.*
echo; echo "=== Logs (com a root) ==="; sudo ls -ld /var/log/cloudnova; sudo ls -l /var/log/cloudnova
echo; echo "=== Logs (com a usuari normal: ha de fallar) ==="; cat /var/log/cloudnova/hello.log
echo; echo "=== Timer ==="; systemctl list-timers hello-cloudnova.timer --no-pager
