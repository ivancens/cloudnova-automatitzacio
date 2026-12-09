<#
.SYNOPSIS
    CloudNova - Setmana 1: tasca de prova "Hello CloudNova!".
.DESCRIPTION
    Escriu una línia a C:\CloudNova\logs\hello.log cada vegada que s'executa.
    L'executa la tasca programada \CloudNova\Hello-CloudNova cada 5 minuts,
    amb el compte integrat SERVICIO LOCAL (sense privilegis d'administrador).
.PARAMETER Origen
    Qui l'executa: tasca | manual
#>
param(
    [string]$Origen = 'manual'
)

$ErrorActionPreference = 'Stop'
$LogFile = 'C:\CloudNova\logs\hello.log'

$linia = '{0} [{1}] [{2}@{3}] Hello CloudNova!' -f `
    (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Origen, [Environment]::UserName, $env:COMPUTERNAME

Add-Content -Path $LogFile -Value $linia -Encoding UTF8
