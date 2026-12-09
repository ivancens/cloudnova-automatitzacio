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

## Setmana 3 — Gestió d'usuaris

La llista oficial d'empleats (`empleats.csv`: `usuari;nom;departament;estat`) mana.
Cada dia a les 07:00 una tasca deixa els comptes del servidor igual que la llista:
`actiu` → alta (o desbloqueig), `bloquejat` → bloqueig, `baixa` → baixa.

| | Linux (ivans2-SRV) | Windows (ivans1-SRV) |
|---|---|---|
| Script | `/opt/cloudnova/scripts/gestio_usuaris.sh` | `C:\CloudNova\scripts\Gestio-Usuaris.ps1` |
| Llista | `/etc/cloudnova/empleats.csv` (600 root) | `C:\CloudNova\config\empleats.csv` (només Administradors) |
| Programació | `cloudnova-usuaris.timer` (07:00, `Persistent=true`) | Tasca `\CloudNova\Sync-Usuaris` (07:00, `StartWhenAvailable`) |
| Compte | root (cal per crear usuaris) | SYSTEM (cal per crear usuaris) |
| Log | `/var/log/cloudnova-usuaris/usuaris.log` | `C:\CloudNova\logs\usuaris.log` |
| Notificació | `syslog` (auth, etiqueta `cloudnova-usuaris`) | Visor d'esdeveniments, origen `CloudNova`, id 9101-9104 (9199 = error) |

**Què fa cada acció**

| Acció | Linux | Windows |
|---|---|---|
| Alta | `useradd` amb el grup del departament i `cloudnova-empleats`, `/home/<usuari>` 700, carpeta del departament 2770, contrasenya aleatòria amb canvi obligat (`chage -d 0`, caducitat 90 dies) | `New-LocalUser` als grups `CloudNova-Empleats` i `CloudNova-<dept>`, carpeta personal i de departament amb ACL pròpia, contrasenya aleatòria que s'ha de canviar en el primer inici |
| Bloqueig | `usermod -L -e 1` i tanca les sessions | `Disable-LocalUser` |
| Desbloqueig | `usermod -U -e ""` | `Enable-LocalUser` |
| Baixa | bloqueja, arxiva `/home/<usuari>` a `/var/backups/cloudnova-baixes` i `userdel -r` | deshabilita, arxiva la carpeta a `C:\CloudNova\baixes` i `Remove-LocalUser` |

**Ús**

```bash
sudo bash setup/setup_setmana3.sh                                   # instal·lació
sudo /opt/cloudnova/scripts/gestio_usuaris.sh alta apuig "Anna Puig" devops
sudo /opt/cloudnova/scripts/gestio_usuaris.sh bloqueig apuig
sudo /opt/cloudnova/scripts/gestio_usuaris.sh desbloqueig apuig
sudo /opt/cloudnova/scripts/gestio_usuaris.sh baixa apuig
sudo /opt/cloudnova/scripts/gestio_usuaris.sh sync                  # aplica la llista
```

```powershell
powershell -ExecutionPolicy Bypass -File .\setup\Setup-Setmana3.ps1  # instal·lació
C:\CloudNova\scripts\Gestio-Usuaris.ps1 -Accio Alta -Usuari apuig -Nom "Anna Puig" -Departament devops
C:\CloudNova\scripts\Gestio-Usuaris.ps1 -Accio Bloqueig -Usuari apuig
C:\CloudNova\scripts\Gestio-Usuaris.ps1 -Accio Desbloqueig -Usuari apuig
C:\CloudNova\scripts\Gestio-Usuaris.ps1 -Accio Baixa -Usuari apuig
C:\CloudNova\scripts\Gestio-Usuaris.ps1 -Accio Sync
```

Les contrasenyes temporals es desen a `/root/cloudnova-credencials` i
`C:\CloudNova\credencials` (només administradors) per lliurar-les a l'empleat.

## Política de seguretat

**1. Mínim privilegi a les tasques**

| Tasca | Linux | Windows |
|---|---|---|
| Hello CloudNova | `svc-cloudnova` (sense shell) | SERVICIO LOCAL |
| Còpia de seguretat | `svc-backup` (sense shell, només lectura de les dades) | SERVICIO LOCAL (només lectura de les dades) |
| Gestió d'usuaris | root | SYSTEM |

- Només la gestió d'usuaris s'executa amb privilegis, perquè crear i esborrar comptes
  ho exigeix. Per compensar-ho, el seu script i la llista d'empleats només els pot
  modificar l'administrador, i l'script **no toca cap compte que no sigui del grup
  d'empleats** de CloudNova: els comptes del sistema i dels administradors queden protegits.
- Les unitats de systemd porten `NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome`
  i `PrivateTmp`. Les tasques de Windows no tenen «privilegis més elevats», excepte la
  de gestió d'usuaris.

**2. Permisos limitats als fitxers**
- Scripts: només els modifica root / Administradors (`/opt/cloudnova/scripts` 755 root,
  `gestio_usuaris.sh` 700; `C:\CloudNova` sense herència i amb ACL explícites).
- Logs: només els llegeixen el compte de servei i els administradors (640 / ACL).
- Dades personals (llista d'empleats, credencials temporals, arxiu de baixes): només
  administradors (600 / 700 a Linux; Administradors i SYSTEM a Windows).
- PowerShell s'executa amb la política `RemoteSigned`.

**3. Comptes d'usuari**
- Els noms d'usuari i de departament es validen abans de fer res.
- Contrasenya inicial aleatòria i canvi obligat en el primer inici de sessió.
- Linux: caducitat de 90 dies i avís 7 dies abans. Windows: mínim 12 caràcters,
  caducitat de 90 dies i bloqueig del compte després de 5 intents fallits (15 min).
- Directori personal privat i carpeta compartida només per als membres del departament.
- La baixa arxiva les dades de l'empleat abans d'esborrar el compte.

**4. Secrets**
- Cap contrasenya ni token al repositori (`.gitignore` bloqueja claus i `.env`).
- Les còpies van a un repositori **privat** amb una **deploy key** per servidor, que
  només dona accés a aquest repositori. La clau privada només la llegeix el compte de
  còpies, i l'empremta de github.com es verifica (`StrictHostKeyChecking=yes`).

**5. Traçabilitat i notificacions**
- Cada execució deixa una línia al seu log amb la data, el compte i el resultat.
- Els errors i les accions sobre usuaris s'envien al `syslog` (Linux) i al Visor
  d'esdeveniments (Windows, origen `CloudNova`), on els pot recollir el monitoratge.
- Historial del Programador de tasques activat; a Linux, `journalctl -u <unitat>`.
- Els logs roten amb `logrotate` per no omplir el disc.
