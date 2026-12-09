# CloudNova — Automatització multiplataforma

PAC 3 · Administració de sistemes operatius · Ivan Serra

Tasques automàtiques per a Linux (cron i systemd) i Windows (Programador de tasques):
còpies de seguretat, gestió d'usuaris i política de seguretat.

## Estructura

```
linux/
  scripts/   scripts Bash
  cron/      fitxers per a /etc/cron.d
  systemd/   unitats .service i .timer
  config/    logrotate i altres configuracions
  setup/     instal·ladors per setmana
windows/
  scripts/   scripts PowerShell
  tasks/     tasques programades exportades (XML)
  setup/     instal·ladors per setmana
docs/
  evidencies/  logs i captures
```

## Setmana 1 — Hello CloudNova!

Una tasca escriu `Hello CloudNova!` en un log cada 5 minuts.

| | Linux (ivans2-SRV) | Windows (ivans1-SRV) |
|---|---|---|
| Script | `/opt/cloudnova/scripts/hello_cloudnova.sh` | `C:\CloudNova\scripts\Hello-CloudNova.ps1` |
| Programació | `/etc/cron.d/hello-cloudnova` i `hello-cloudnova.timer` | Tasca `\CloudNova\Hello-CloudNova` |
| Compte | `svc-cloudnova` (sistema, sense shell) | `SERVICIO LOCAL` |
| Log | `/var/log/cloudnova/hello.log` | `C:\CloudNova\logs\hello.log` |

**Instal·lació**

```bash
# Linux, des de la carpeta linux/
sudo bash setup/setup_setmana1.sh
```

```powershell
# Windows (Administrador), des de la carpeta windows\
powershell -ExecutionPolicy Bypass -File .\setup\Setup-Setmana1.ps1
```

## Política de seguretat

*(en construcció: es completa a la setmana 3)*

- Cap tasca s'executa com a root ni com a Administrador.
- Els scripts només els pot modificar root o el grup Administradors.
- Els logs només els pot llegir el compte de servei i els administradors.
