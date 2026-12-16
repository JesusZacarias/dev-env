# lib/packages.ps1 — Capa 1 en Windows: instala/actualiza los paquetes de packages\winget.json, más Herdr.
# Requiere lib\common.ps1 cargado antes.

# Códigos de salida de winget (verificados)
$script:WINGET_NOT_FOUND = -1978335212   # 'list': paquete no instalado
$script:WINGET_NO_UPDATE = -1978335189   # 'upgrade': ya está en la última versión

$script:WingetCommon = @('-e', '--source', 'winget', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')

function Test-WingetInstalled {
    param([Parameter(Mandatory)][string]$Id)
    winget list --id $Id -e --accept-source-agreements *> $null
    $LASTEXITCODE -eq 0
}

# Devuelve los paquetes del manifiesto que aplican al perfil/flags actuales.
function Get-WingetSelection {
    param([string]$Manifest, [string]$Tier, [bool]$SkipGui)
    $all = (Get-Content $Manifest -Raw -Encoding UTF8 | ConvertFrom-Json).packages
    foreach ($p in $all) {
        $reason = $null
        if ($p.PSObject.Properties['enabled'] -and -not $p.enabled) { $reason = 'desactivado en winget.json' }
        elseif ($p.group -eq 'full' -and $Tier -ne 'full') { $reason = 'opcional (usa -Full)' }
        elseif ($p.group -eq 'extra' -and $Tier -eq 'minimal') { $reason = 'omitido por -Minimal' }
        elseif ($p.gui -and $SkipGui) { $reason = 'GUI omitida por -SkipGui' }
        [pscustomobject]@{ Package = $p; Skip = $reason }
    }
}

function Install-WingetPackages {
    param(
        [Parameter(Mandatory)][string]$Manifest,
        [string]$Tier = 'normal',
        [bool]$SkipGui = $false
    )
    $failed = @()
    foreach ($item in Get-WingetSelection -Manifest $Manifest -Tier $Tier -SkipGui $SkipGui) {
        $p = $item.Package
        if ($item.Skip) { Write-Log "– $($p.name): $($item.Skip)"; continue }
        try {
            if (Test-WingetInstalled $p.id) {
                Write-Log "$($p.name): instalado, buscando actualización..."
                Invoke-Native winget (@('upgrade', '--id', $p.id) + $WingetCommon) -OkCodes 0, $WINGET_NO_UPDATE
            } else {
                Write-Log "$($p.name): no instalado"
                Invoke-Native winget (@('install', '--id', $p.id) + $WingetCommon) -OkCodes 0
            }
            if (-not $DevEnv.DryRun) { Write-Log -Level Ok "$($p.name) listo." }
        } catch {
            Write-Log -Level Error "$($p.name): $($_.Exception.Message)"
            $failed += $p.name
        }
    }
    Update-SessionPath
    if ($failed) { throw "Fallaron: $($failed -join ', '). Corrige y vuelve a ejecutar (es idempotente)." }
}

# Herdr (app para trabajar con agentes): no está en winget, usa su instalador oficial, que verifica el SHA-256.
# Si falla, sólo avisa: el resto del entorno no depende de él. Después se actualiza solo.
function Install-Herdr {
    param([bool]$SkipGui = $false)
    if ($SkipGui) { Write-Log '– Herdr: GUI omitida por -SkipGui'; return }
    $exe = Join-Path $env:LOCALAPPDATA 'Programs\herdr-app\herdr-app.exe'
    if (Test-Path $exe) { Write-Log -Level Ok 'Herdr presente (se actualiza solo).'; return }
    try {
        Invoke-Step 'Instalar Herdr (instalador oficial: irm https://releases.herdr.dev/app/install.ps1 | iex)' {
            Invoke-RestMethod https://releases.herdr.dev/app/install.ps1 | Invoke-Expression
            if (-not (Test-Path $exe)) { throw "no se encontró $exe tras instalar" }
            Write-Log -Level Ok 'Herdr listo.'
        }
    } catch { Write-Log -Level Warn "Herdr no se instaló: $($_.Exception.Message)" }
}
