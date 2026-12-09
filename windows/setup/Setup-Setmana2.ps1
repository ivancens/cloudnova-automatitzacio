<#
.SYNOPSIS
    CloudNova - Instal·lació de la setmana 2 (Windows): còpia de seguretat diària.
.DESCRIPTION
    Executar com a Administrador des de la carpeta windows\:
        powershell -ExecutionPolicy Bypass -File .\setup\Setup-Setmana2.ps1
#>
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Cal executar-lo com a Administrador.'
}

$Dades   = 'C:\CloudNova\dades'
$Base    = 'C:\CloudNova\backup'
$Scripts = 'C:\CloudNova\scripts'
$Logs    = 'C:\CloudNova\logs'
$GitBin  = 'C:\Program Files\Git\usr\bin'

$SID_ADMINS  = '*S-1-5-32-544'
$SID_SYSTEM  = '*S-1-5-18'
$SID_LOCALSV = '*S-1-5-19'
$CompteTasca = (New-Object Security.Principal.SecurityIdentifier 'S-1-5-19').Translate([Security.Principal.NTAccount]).Value

if (-not (Test-Path "$GitBin\ssh-keygen.exe")) { throw 'No es troba Git for Windows a C:\Program Files\Git.' }

# 1. Directori que es copia, amb dades d'exemple. La tasca només el pot llegir.
New-Item -ItemType Directory -Path $Dades -Force | Out-Null
if (-not (Get-ChildItem $Dades)) {
    Set-Content "$Dades\empleats.csv" "id;nom;departament;alta`r`n1;Anna Puig;DevOps;2026-09-01`r`n2;Marc Soler;Sistemes;2026-10-15" -Encoding UTF8
    Set-Content "$Dades\app.conf" "[servidor]`r`nnom=ivans1-srv`r`nentorn=produccio`r`nport=8080" -Encoding UTF8
    Set-Content "$Dades\informe.txt" "Informe setmanal de CloudNova - $(Get-Date -Format 'yyyy-MM-dd')" -Encoding UTF8
}
icacls $Dades /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${SID_LOCALSV}:(OI)(CI)R" | Out-Null
Write-Host "[OK] Dades a copiar: $Dades"

# 2. Carpeta de treball de les còpies (clau SSH + còpia local del repositori)
New-Item -ItemType Directory -Path "$Base\.ssh" -Force | Out-Null
if (-not (Test-Path "$Base\.ssh\id_ed25519")) {
    & "$GitBin\ssh-keygen.exe" -q -t ed25519 -N '""' -C 'deploy-ivans1-srv' -f "$Base\.ssh\id_ed25519"
}
& "$GitBin\ssh-keyscan.exe" -t ed25519 github.com 2>$null | Set-Content "$Base\.ssh\known_hosts" -Encoding ASCII
icacls $Base /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${SID_LOCALSV}:(OI)(CI)M" | Out-Null
icacls "$Base\.ssh" /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${SID_LOCALSV}:(OI)(CI)R" | Out-Null
Write-Host '[OK] Clau SSH creada. Empremta de github.com (ha de ser SHA256:+DiY3wvvV6TuJJhbpZisF/zLDA0zPMSvHdkr4UvCOqU):'
Write-Host ('     ' + ((& "$GitBin\ssh-keygen.exe" -lf "$Base\.ssh\known_hosts") -split ' ')[1])

# 3. Script i origen del Visor d'esdeveniments per als avisos d'error
Copy-Item '.\scripts\Backup-CloudNova.ps1' $Scripts -Force
Unblock-File "$Scripts\Backup-CloudNova.ps1"
if (-not [Diagnostics.EventLog]::SourceExists('CloudNova')) { New-EventLog -LogName Application -Source CloudNova }
Write-Host '[OK] Script a C:\CloudNova\scripts i avisos al Visor d''esdeveniments'

# 4. Tasca programada: cada dia a les 02:00 amb SERVICIO LOCAL
$accio = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File `"$Scripts\Backup-CloudNova.ps1`""
$disparador = New-ScheduledTaskTrigger -Daily -At '02:00'
$compte = New-ScheduledTaskPrincipal -UserId $CompteTasca -LogonType ServiceAccount -RunLevel Limited
$opcions = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 15) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName 'Backup-CloudNova' -TaskPath '\CloudNova\' `
    -Action $accio -Trigger $disparador -Principal $compte -Settings $opcions `
    -Description 'CloudNova - Setmana 2: còpia diària de C:\CloudNova\dades al repositori privat de GitHub.' -Force | Out-Null
Export-ScheduledTask -TaskName 'Backup-CloudNova' -TaskPath '\CloudNova\' |
    Out-File 'C:\CloudNova\config\Backup-CloudNova.xml' -Encoding UTF8
Write-Host "[OK] Tasca \CloudNova\Backup-CloudNova registrada (cada dia a les 02:00, compte: $CompteTasca)"

Write-Host "`n================ PAS MANUAL ================"
Write-Host 'Afegeix aquesta clau a GitHub > cloudnova-backups > Settings > Deploy keys'
Write-Host "(títol: ivans1-srv, marca 'Allow write access'):`n"
Get-Content "$Base\.ssh\id_ed25519.pub"
Write-Host "`nDesprés, primera còpia de prova:  Start-ScheduledTask -TaskPath \CloudNova\ -TaskName Backup-CloudNova"
