<#
.SYNOPSIS
    CloudNova - Setmana 2: còpia de seguretat diària cap a GitHub (opció A).
.DESCRIPTION
    1. Comprimeix C:\CloudNova\dades en un .zip amb data i hora.
    2. Calcula el checksum SHA-256 per poder comprovar-ne la integritat.
    3. El desa al repositori privat cloudnova-backups (carpeta windows/),
       esborra les còpies més antigues (retenció) i fa commit + push.
    S'executa cada dia amb el compte SERVICIO LOCAL. L'accés a GitHub és amb
    una deploy key que només pot escriure en aquest repositori.
#>
$ErrorActionPreference = 'Stop'

$Origen   = 'C:\CloudNova\dades'
$Base     = 'C:\CloudNova\backup'
$RepoDir  = "$Base\repo"
$Remot    = 'git@github.com:ivancens/cloudnova-backups.git'
$SubDir   = 'windows'
$Retencio = 7
$Log      = 'C:\CloudNova\logs\backup.log'

$env:HOME = $Base
$clau  = "$Base/.ssh/id_ed25519" -replace '\\', '/'
$hosts = "$Base/.ssh/known_hosts" -replace '\\', '/'
$env:GIT_SSH_COMMAND = "ssh -i `"$clau`" -o IdentitiesOnly=yes -o UserKnownHostsFile=`"$hosts`" -o StrictHostKeyChecking=yes"

function Write-Log([string]$Nivell, [string]$Text) {
    Add-Content -Path $Log -Value ('{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Nivell, $Text) -Encoding UTF8
}
function Invoke-Git {
    & git @args
    if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') ha fallat (codi $LASTEXITCODE)" }
}

try {
    Write-Log INFO "Inici de la còpia de $Origen"

    # Primera execució: es clona el repositori de còpies
    if (-not (Test-Path "$RepoDir\.git")) {
        Invoke-Git clone -q $Remot $RepoDir
        Invoke-Git -C $RepoDir config user.name  'SERVICIO LOCAL (ivans1-srv)'
        Invoke-Git -C $RepoDir config user.email 'backup@ivans1-srv.local'
        Write-Log INFO "Repositori clonat a $RepoDir"
    }
    Set-Location $RepoDir
    Invoke-Git pull -q --rebase

    # 1-2. Còpia comprimida + checksum
    $data = Get-Date -Format 'yyyy-MM-dd_HHmm'
    $nom  = "backup_ivans1-srv_$data.zip"
    New-Item -ItemType Directory -Path $SubDir -Force | Out-Null
    Compress-Archive -Path $Origen -DestinationPath "$SubDir\$nom" -CompressionLevel Optimal
    $hash = (Get-FileHash "$SubDir\$nom" -Algorithm SHA256).Hash.ToLower()
    Set-Content -Path "$SubDir\$nom.sha256" -Value "$hash  $nom" -Encoding ASCII
    $mida    = '{0:N1} KB' -f ((Get-Item "$SubDir\$nom").Length / 1KB)
    $fitxers = (Get-ChildItem $Origen -Recurse -File).Count

    # 3. Retenció: només es guarden les últimes $Retencio còpies
    Get-ChildItem "$SubDir\backup_*.zip" | Sort-Object LastWriteTime -Descending |
        Select-Object -Skip $Retencio | ForEach-Object {
            Invoke-Git rm -q --ignore-unmatch "$SubDir/$($_.Name)" "$SubDir/$($_.Name).sha256"
            Write-Log INFO "Retenció: esborrada $($_.Name)"
        }

    Invoke-Git add $SubDir
    Invoke-Git commit -q -m "Còpia ivans1-srv $data ($fitxers fitxers, $mida)"
    & git push -q
    if ($LASTEXITCODE -ne 0) { Invoke-Git pull -q --rebase; Invoke-Git push -q }

    $commit = (& git rev-parse --short HEAD)
    Write-Log OK "$nom ($fitxers fitxers, $mida) pujada a GitHub - commit $commit"
}
catch {
    Write-Log ERROR "La còpia ha fallat: $($_.Exception.Message)"
    # Avís per a l'administrador al Visor d'esdeveniments (Aplicació, origen CloudNova)
    Write-EventLog -LogName Application -Source CloudNova -EventId 9001 -EntryType Error `
        -Message "Còpia de seguretat de CloudNova fallida: $($_.Exception.Message)"
    exit 1
}
