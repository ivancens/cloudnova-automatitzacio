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

## Setmana 2 — Còpia de seguretat diària a GitHub (opció A)

Cada dia a les 02:00 es comprimeix un directori de dades, se'n calcula el checksum
SHA-256 i es puja al repositori **privat** `cloudnova-backups` (carpetes `linux/` i
`windows/`). Es guarden les **7 últimes** còpies.

| | Linux (ivans2-SRV) | Windows (ivans1-SRV) |
|---|---|---|
| Dades | `/srv/cloudnova/dades` | `C:\CloudNova\dades` |
| Script | `/opt/cloudnova/scripts/backup_cloudnova.sh` | `C:\CloudNova\scripts\Backup-CloudNova.ps1` |
| Programació | `cloudnova-backup.timer` (02:00, `Persistent=true`) | Tasca `\CloudNova\Backup-CloudNova` (02:00, `StartWhenAvailable`) |
| Compte | `svc-backup` (sistema, sense shell) | `SERVICIO LOCAL` |
| Accés a GitHub | Deploy key pròpia (només aquest repo, escriptura) | Deploy key pròpia (només aquest repo, escriptura) |
| Log | `/var/log/cloudnova-backup/backup.log` | `C:\CloudNova\logs\backup.log` |
| Avís d'error | `syslog` (`logger -p user.err`) | Visor d'esdeveniments (Aplicació, origen `CloudNova`, id 9001) |

**Instal·lació**

```bash
sudo bash setup/setup_setmana2.sh          # Linux, des de linux/
```

```powershell
powershell -ExecutionPolicy Bypass -File .\setup\Setup-Setmana2.ps1   # Windows, des de windows\
```

L'instal·lador mostra la clau pública: cal afegir-la a **cloudnova-backups › Settings ›
Deploy keys** amb *Allow write access*. Després es pot llançar una còpia de prova:

```bash
sudo systemctl start cloudnova-backup.service
```

```powershell
Start-ScheduledTask -TaskPath \CloudNova\ -TaskName Backup-CloudNova
```

**Comprovar una còpia:** `sha256sum -c backup_*.sha256` (Linux) o comparar
`Get-FileHash` amb el fitxer `.sha256` (Windows).

## Política de seguretat

*(en construcció: es completa a la setmana 3)*

- Cap tasca s'executa com a root ni com a Administrador.
- Els scripts només els pot modificar root o el grup Administradors.
- Els logs només els pot llegir el compte de servei i els administradors.
