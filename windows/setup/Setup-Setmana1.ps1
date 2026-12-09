<#
.SYNOPSIS
    CloudNova - Instal·lació de la setmana 1 (Windows).
.DESCRIPTION
    Executar com a Administrador des de la carpeta windows\:
        powershell -ExecutionPolicy Bypass -File .\setup\Setup-Setmana1.ps1
    (El Bypass només cal per a aquest instal·lador; la tasca fa servir RemoteSigned.)
#>
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Cal executar-lo com a Administrador.'
}

$Base    = 'C:\CloudNova'
$Scripts = "$Base\scripts"
$Logs    = "$Base\logs"
$Config  = "$Base\config"

# SID dels comptes (així funciona igual en un Windows en castellà o en anglès)
$SID_ADMINS  = '*S-1-5-32-544'   # Administradores
$SID_SYSTEM  = '*S-1-5-18'       # SYSTEM
$SID_LOCALSV = '*S-1-5-19'       # SERVICIO LOCAL
$CompteTasca = (New-Object Security.Principal.SecurityIdentifier 'S-1-5-19').Translate([Security.Principal.NTAccount]).Value

# 1. Carpetes
foreach ($d in $Base, $Scripts, $Logs, $Config) { New-Item -ItemType Directory -Path $d -Force | Out-Null }

# 2. Script (es desbloqueja perquè funcioni amb RemoteSigned)
Copy-Item '.\scripts\Hello-CloudNova.ps1' $Scripts -Force
Unblock-File "$Scripts\Hello-CloudNova.ps1"
Write-Host '[OK] Script a C:\CloudNova\scripts'

# 3. Permisos NTFS (sense herència): mínim privilegi
#    - arrel i config: només Administradors i SYSTEM
#    - scripts: el compte de la tasca només pot llegir i executar
#    - logs: el compte de la tasca hi pot escriure
icacls $Base    /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${SID_LOCALSV}:RX" | Out-Null
icacls $Config  /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" | Out-Null
icacls $Scripts /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${SID_LOCALSV}:(OI)(CI)RX" | Out-Null
icacls $Logs    /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${SID_LOCALSV}:(OI)(CI)M" | Out-Null
Write-Host '[OK] Permisos NTFS aplicats'

# 4. Historial del Programador de tasques (per a les evidències)
wevtutil set-log Microsoft-Windows-TaskScheduler/Operational /enabled:true

# 5. Tasca programada: cada 5 minuts, amb SERVICIO LOCAL
$accio = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File `"$Scripts\Hello-CloudNova.ps1`" -Origen tasca"
$disparador = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 5)
$compte = New-ScheduledTaskPrincipal -UserId $CompteTasca -LogonType ServiceAccount -RunLevel Limited
$opcions = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 2) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName 'Hello-CloudNova' -TaskPath '\CloudNova\' `
    -Action $accio -Trigger $disparador -Principal $compte -Settings $opcions `
    -Description 'CloudNova - Setmana 1: escriu Hello CloudNova! al log cada 5 minuts.' -Force | Out-Null
Write-Host "[OK] Tasca \CloudNova\Hello-CloudNova registrada (compte: $CompteTasca)"

# 6. Exportació de la tasca en XML (fitxer de configuració per al repositori)
Export-ScheduledTask -TaskName 'Hello-CloudNova' -TaskPath '\CloudNova\' |
    Out-File "$Config\Hello-CloudNova.xml" -Encoding UTF8
Write-Host '[OK] Exportada a C:\CloudNova\config\Hello-CloudNova.xml'

# 7. Prova immediata
Start-ScheduledTask -TaskName 'Hello-CloudNova' -TaskPath '\CloudNova\'
Start-Sleep -Seconds 5
Write-Host "`nDarreres línies del log:"
Get-Content "$Logs\hello.log" -Tail 3
