<#
.SYNOPSIS
    CloudNova - Setmana 3: gestió automatitzada de comptes d'usuari (Windows).
.DESCRIPTION
    Gestio-Usuaris.ps1 -Accio Alta -Usuari apuig -Nom "Anna Puig" -Departament devops
    Gestio-Usuaris.ps1 -Accio Bloqueig    -Usuari apuig
    Gestio-Usuaris.ps1 -Accio Desbloqueig -Usuari apuig
    Gestio-Usuaris.ps1 -Accio Baixa       -Usuari apuig
    Gestio-Usuaris.ps1 -Accio Sync [-Csv C:\CloudNova\config\empleats.csv]

    El mode Sync llegeix la llista oficial d'empleats (usuari;nom;departament;estat)
    i deixa el sistema igual que la llista: estat = actiu | bloquejat | baixa.
    El fa servir la tasca diària \CloudNova\Sync-Usuaris.

    Seguretat: només toca comptes del grup CloudNova-Empleats (mai comptes del
    sistema), valida els noms i registra cada acció al log i al Visor d'esdeveniments.
#>
param(
    [Parameter(Mandatory)][ValidateSet('Alta', 'Bloqueig', 'Desbloqueig', 'Baixa', 'Sync')][string]$Accio,
    [string]$Usuari,
    [string]$Nom,
    [string]$Departament,
    [string]$Csv = 'C:\CloudNova\config\empleats.csv'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web

$GrupBase   = 'CloudNova-Empleats'
$UsuarisDir = 'C:\CloudNova\usuaris'
$DeptsDir   = 'C:\CloudNova\departaments'
$CredDir    = 'C:\CloudNova\credencials'
$BaixesDir  = 'C:\CloudNova\baixes'
$Log        = 'C:\CloudNova\logs\usuaris.log'
$SID_ADMINS = '*S-1-5-32-544'
$SID_SYSTEM = '*S-1-5-18'
$IdsEvent   = @{ INFO = 9100; Alta = 9101; Bloqueig = 9102; Desbloqueig = 9103; Baixa = 9104; ERROR = 9199 }

function Write-Log([string]$Nivell, [string]$Text, [string]$Tipus = 'INFO') {
    $qui = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    Add-Content $Log ('{0} [{1}] [{2}] {3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Nivell, $qui, $Text) -Encoding UTF8
    # Notificació: cada acció queda al Visor d'esdeveniments (Aplicació, origen CloudNova)
    $entrada = if ($Nivell -eq 'ERROR') { 'Error' } else { 'Information' }
    Write-EventLog -LogName Application -Source CloudNova -EventId $IdsEvent[$Tipus] -EntryType $entrada -Message $Text
    Write-Host "[$Nivell] $Text"
}

function Test-NomUsuari([string]$u) { if ($u -notmatch '^[a-z][a-z0-9._-]{2,19}$') { throw "Nom d'usuari no vàlid: '$u'" } }
function Test-Departament([string]$d) { if ($d -notmatch '^[a-z]{2,20}$') { throw "Departament no vàlid: '$d'" } }
function Get-Compte([string]$u) { Get-LocalUser -Name $u -ErrorAction SilentlyContinue }

function Assert-Empleat([string]$u) {
    # Barrera de seguretat: no es gestiona cap compte que no sigui d'un empleat
    if (-not (Get-Compte $u)) { throw "L'usuari '$u' no existeix" }
    $membres = Get-LocalGroupMember -Group $GrupBase -ErrorAction SilentlyContinue | ForEach-Object { ($_.Name -split '\\')[-1] }
    if ($membres -notcontains $u) { throw "'$u' no és un compte d'empleat de CloudNova: no es toca" }
}

function Set-Acl-Carpeta([string]$Ruta, [string]$Qui) {
    New-Item -ItemType Directory -Path $Ruta -Force | Out-Null
    icacls $Ruta /inheritance:r /grant:r "${SID_ADMINS}:(OI)(CI)F" "${SID_SYSTEM}:(OI)(CI)F" "${Qui}:(OI)(CI)M" | Out-Null
}

function New-Empleat([string]$u, [string]$n, [string]$d) {
    Test-NomUsuari $u; Test-Departament $d
    if (Get-Compte $u) { Write-Log INFO "Alta: '$u' ja existeix, no es fa res"; return }

    foreach ($g in $GrupBase, "CloudNova-$d") {
        if (-not (Get-LocalGroup -Name $g -ErrorAction SilentlyContinue)) { New-LocalGroup -Name $g -Description 'CloudNova' | Out-Null }
    }

    # Contrasenya temporal aleatòria que s'ha de canviar en el primer inici de sessió
    $pass = [Web.Security.Membership]::GeneratePassword(14, 2) + 'Aa1'
    New-LocalUser -Name $u -FullName $n -Description "CloudNova - $d" `
        -Password (ConvertTo-SecureString $pass -AsPlainText -Force) | Out-Null
    $adsi = [ADSI]"WinNT://$env:COMPUTERNAME/$u,user"; $adsi.PasswordExpired = 1; $adsi.SetInfo()
    Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $u     # Usuarios
    Add-LocalGroupMember -Group $GrupBase -Member $u
    Add-LocalGroupMember -Group "CloudNova-$d" -Member $u

    # Carpeta personal (només l'usuari i els administradors) i del departament
    Set-Acl-Carpeta "$UsuarisDir\$u" $u
    Set-Acl-Carpeta "$DeptsDir\$d" "CloudNova-$d"

    Set-Content "$CredDir\$u.txt" "usuari: $u`r`ncontrasenya temporal: $pass`r`ndata: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -Encoding UTF8
    Write-Log OK "Alta de '$u' ($n) al departament '$d'. Credencials a $CredDir\$u.txt" Alta
}

function Lock-Empleat([string]$u) {
    Test-NomUsuari $u; Assert-Empleat $u
    if (-not (Get-Compte $u).Enabled) { Write-Log INFO "'$u' ja estava bloquejat"; return }
    Disable-LocalUser -Name $u
    Write-Log OK "Bloqueig de '$u': no pot iniciar sessió" Bloqueig
}

function Unlock-Empleat([string]$u) {
    Test-NomUsuari $u; Assert-Empleat $u
    if ((Get-Compte $u).Enabled) { return }
    Enable-LocalUser -Name $u
    Write-Log OK "Desbloqueig de '$u'" Desbloqueig
}

function Remove-Empleat([string]$u) {
    Test-NomUsuari $u; Assert-Empleat $u
    $compte = Get-Compte $u
    Disable-LocalUser -Name $u
    # Abans d'esborrar, s'arxiva la carpeta personal (només la poden llegir els administradors)
    $arxiu = "$BaixesDir\${u}_$(Get-Date -Format 'yyyy-MM-dd_HHmm').zip"
    if (Get-ChildItem "$UsuarisDir\$u" -Force -ErrorAction SilentlyContinue) {
        Compress-Archive -Path "$UsuarisDir\$u" -DestinationPath $arxiu
    } else { $arxiu = '(carpeta buida, no cal arxiu)' }
    Remove-LocalUser -Name $u
    Remove-Item "$UsuarisDir\$u" -Recurse -Force -ErrorAction SilentlyContinue
    Get-CimInstance Win32_UserProfile | Where-Object SID -eq $compte.SID.Value | Remove-CimInstance -ErrorAction SilentlyContinue
    Remove-Item "$CredDir\$u.txt" -Force -ErrorAction SilentlyContinue
    Write-Log OK "Baixa de '$u': compte esborrat, carpeta arxivada a $arxiu" Baixa
}

function Sync-Empleats([string]$Fitxer) {
    if (-not (Test-Path $Fitxer)) { throw "No es troba $Fitxer" }
    Write-Log INFO "Sincronització amb $Fitxer"
    $errors = 0
    foreach ($f in Import-Csv $Fitxer -Delimiter ';' -Encoding UTF8) {
        try {
            switch ($f.estat.Trim()) {
                'actiu'     { if (Get-Compte $f.usuari) { Unlock-Empleat $f.usuari } else { New-Empleat $f.usuari $f.nom $f.departament } }
                'bloquejat' { if (Get-Compte $f.usuari) { Lock-Empleat $f.usuari } else { Write-Log INFO "'$($f.usuari)' bloquejat però no existeix" } }
                'baixa'     { if (Get-Compte $f.usuari) { Remove-Empleat $f.usuari } }
                default     { throw "Estat desconegut per a '$($f.usuari)': '$($f.estat)'" }
            }
        }
        catch { $errors++; Write-Log ERROR $_.Exception.Message ERROR }
    }
    Write-Log INFO "Sincronització acabada ($errors errors)"
    if ($errors) { exit 1 }
}

try {
    switch ($Accio) {
        'Alta'        { if (-not ($Usuari -and $Nom -and $Departament)) { throw 'Alta: calen -Usuari, -Nom i -Departament' }
                        New-Empleat $Usuari $Nom $Departament }
        'Bloqueig'    { Lock-Empleat $Usuari }
        'Desbloqueig' { Unlock-Empleat $Usuari }
        'Baixa'       { Remove-Empleat $Usuari }
        'Sync'        { Sync-Empleats $Csv }
    }
}
catch {
    Write-Log ERROR $_.Exception.Message ERROR
    exit 1
}
