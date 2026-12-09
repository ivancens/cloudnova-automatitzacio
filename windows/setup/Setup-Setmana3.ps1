<#
.SYNOPSIS
    CloudNova - Instal·lació de la setmana 3 (Windows): gestió d'usuaris.
.DESCRIPTION
    Executar com a Administrador des de la carpeta windows\:
        powershell -ExecutionPolicy Bypass -File .\setup\Setup-Setmana3.ps1
#>
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Cal executar-lo com a Administrador.'
}

$SID_ADMINS = '*S-1-5-32-544'
$SID_SYSTEM = '*S-1-5-18'
$CompteSystem = (New-Object Security.Principal.SecurityIdentifier 'S-1-5-18').Translate([Security.Principal.NTAccount]).Value

# 1. Script i llista oficial d'empleats (config: només Administradors i SYSTEM)
Copy-Item '.\scripts\Gestio-Usuaris.ps1' 'C:\CloudNova\scripts' -Force
Unblock-File 'C:\CloudNova\scripts\Gestio-Usuaris.ps1'
if (-not (Test-Path 'C:\CloudNova\config\empleats.csv')) { Copy-Item '.\config\empleats.csv' 'C:\CloudNova\config\' }
Write-Host '[OK] Script a C:\CloudNova\scripts i llista a C:\CloudNova\config\empleats.csv'

# 2. Carpetes: usuaris, departaments, credencials temporals i arxiu de baixes
foreach ($d in 'usuaris', 'departaments', 'credencials', 'baixes') {
    New-Item -ItemType Directory -Path "C:\CloudNova\$d" -Force | Out-Null
    icacls "C:\CloudNova\$d" /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" | Out-Null
}
Write-Host '[OK] Carpetes usuaris, departaments, credencials i baixes (només Administradors)'

# 3. Política de contrasenyes i bloqueig per intents fallits
net accounts /minpwlen:12 /maxpwage:90 /lockoutthreshold:5 /lockoutduration:15 /lockoutwindow:15 | Out-Null
Write-Host '[OK] Política: mínim 12 caràcters, caducitat 90 dies, bloqueig després de 5 intents (15 min)'

# 4. Tasca diària de sincronització (07:00). Crear i esborrar usuaris requereix
#    privilegis: és l'única tasca de CloudNova que s'executa amb SYSTEM.
$accio = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "C:\CloudNova\scripts\Gestio-Usuaris.ps1" -Accio Sync'
$disparador = New-ScheduledTaskTrigger -Daily -At '07:00'
$compte = New-ScheduledTaskPrincipal -UserId $CompteSystem -LogonType ServiceAccount -RunLevel Highest
$opcions = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
Register-ScheduledTask -TaskName 'Sync-Usuaris' -TaskPath '\CloudNova\' -Action $accio -Trigger $disparador `
    -Principal $compte -Settings $opcions -Force `
    -Description 'CloudNova - Setmana 3: sincronitza els comptes amb C:\CloudNova\config\empleats.csv.' | Out-Null
Export-ScheduledTask -TaskName 'Sync-Usuaris' -TaskPath '\CloudNova\' | Out-File 'C:\CloudNova\config\Sync-Usuaris.xml' -Encoding UTF8
Write-Host '[OK] Tasca \CloudNova\Sync-Usuaris registrada (cada dia a les 07:00)'

# 5. Primera sincronització: crea els empleats de la llista
Write-Host ''
& 'C:\CloudNova\scripts\Gestio-Usuaris.ps1' -Accio Sync
