#!/usr/bin/env bash
# Evidencies setmana 1: execucions automatiques (cron + systemd)
echo "=== Log ==="; sudo tail -n 12 /var/log/cloudnova/hello.log
echo; echo "=== journal systemd ==="; journalctl -u hello-cloudnova.service -n 6 --no-pager
echo; echo "=== syslog cron ==="; grep CRON /var/log/syslog | grep hello | tail -n 3
