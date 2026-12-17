<#
.SYNOPSIS
    Script maestro del entorno de desarrollo (Windows).
.DESCRIPTION
    Idempotente: instala lo que falta y actualiza lo demás. Si se ejecuta con
    Windows PowerShell 5.1, instala PowerShell 7 y se relanza con él.
.EXAMPLE
    .\bootstrap.ps1 -DryRun          # sólo muestra qué haría
    .\bootstrap.ps1                  # instalación normal
    .\bootstrap.ps1 -Minimal         # sólo el núcleo
    .\bootstrap.ps1 -Full            # núcleo + opcionales
    .\bootstrap.ps1 -Mode update     # actualiza todo lo instalado
    .\bootstrap.ps1 -Mode check      # busca actualizaciones, sin instalar nada
    .\bootstrap.ps1 -Mode upgrade    # las instala (todas, o sólo -Only uv,GitHub.cli)
    .\bootstrap.ps1 -Mode restore    # vuelve a las versiones de mise anteriores a la última actualización
    .\bootstrap.ps1 -Yes            # sin preguntas: usa valores por defecto
#>
[CmdletBinding()]
param(
    [ValidateSet('install', 'update', 'check', 'upgrade', 'restore')][string]$Mode = 'install',
    [switch]$DryRun,
    [switch]$Minimal,
    [switch]$SkipGui,
    [switch]$Full,
    [switch]$Yes,         # aceptar valores por defecto sin preguntar (nombre, email, vault)
    [string[]]$Only,      # con -Mode upgrade: ids separados por comas
    [switch]$Json         # con -Mode check: resultado en JSON (lo usa el instalador gráfico)
)
$ErrorActionPreference = 'Stop'
# Ejecutado desde el instalador gráfico: la salida va a un pipe y debe ser UTF-8 (tildes, ✔ ✖).
if ($env:DEV_ENV_GUI) { try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { } }

# ---------- 0. Asegurar PowerShell 7 (este bloque debe funcionar en 5.1) ----------
if ($PSVersionTable.PSVersion.Major -lt 7) {
    # winget puede instalar pwsh como MSI (Program Files) o como MSIX (alias en WindowsApps).
    function Find-Pwsh {
        $c = Get-Command pwsh -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { return $c.Source }
        foreach ($p in (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'), (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\pwsh.exe')) {
            if (Test-Path $p) { return $p }
        }
    }
    $pwsh = Find-Pwsh

    if (-not $pwsh -and $Mode -ne 'check') {   # 'check' sólo lee: sigue en 5.1
        if ($DryRun) {
            Write-Host '[dry-run] winget install --id Microsoft.PowerShell -e  (y relanzar con pwsh 7)' -ForegroundColor DarkCyan
            Write-Host '[dry-run] Continuando la simulación en Windows PowerShell 5.1...' -ForegroundColor DarkCyan
        } else {
            Write-Host '==> Instalando PowerShell 7...' -ForegroundColor Cyan
            winget install --id Microsoft.PowerShell -e --source winget --accept-package-agreements --accept-source-agreements
            $pwsh = Find-Pwsh
            if (-not $pwsh) { throw 'No se encontró pwsh 7 tras instalarlo. Abre una terminal nueva y vuelve a ejecutar.' }
        }
    }

    if ($pwsh) {
        [Console]::OutputEncoding = [Text.Encoding]::UTF8   # para que las tildes de pwsh 7 se vean bien aquí
        $relaunch = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, '-Mode', $Mode)
        foreach ($s in 'DryRun', 'Minimal', 'SkipGui', 'Full', 'Yes') { if ((Get-Variable $s).Value) { $relaunch += "-$s" } }
        if ($Only) { $relaunch += @('-Only', ($Only -join ',')) }
        if ($Json) { $relaunch += '-Json' }
        & $pwsh @relaunch
        exit $LASTEXITCODE
    }
}

# ---------- Inicialización ----------
. (Join-Path $PSScriptRoot 'lib\common.ps1')
. (Join-Path $PSScriptRoot 'lib\packages.ps1')
. (Join-Path $PSScriptRoot 'lib\mise.ps1')
. (Join-Path $PSScriptRoot 'lib\dotfiles.ps1')
. (Join-Path $PSScriptRoot 'lib\claude.ps1')
. (Join-Path $PSScriptRoot 'lib\vault.ps1')
. (Join-Path $PSScriptRoot 'lib\updates.ps1')
$DevEnv.DryRun = [bool]$DryRun
if ($Mode -eq 'check' -and $Json) { Show-Updates $true; exit 0 }   # sin log: la salida es sólo el JSON
Initialize-DevEnvLog -Name "bootstrap-$Mode"

if ($Minimal -and $Full) { Write-Log -Level Error '-Minimal y -Full son incompatibles.'; exit 1 }
$profileName = if ($Minimal) { 'minimal' } elseif ($Full) { 'full' } else { 'normal' }

$TotalSteps = 8
function Write-StepHeader([int]$n, [string]$title) { Write-Log -Level Step "[$n/$TotalSteps] $title" }

# ---------- Pasos ----------

function Step-DetectSystem {
    Write-StepHeader 1 'Detectar sistema'
    $info = Get-OSInfo
    Write-Log "SO: $($info.Name) ($($info.Version)), arquitectura: $($info.Arch)"
    Write-Log "PowerShell: $($PSVersionTable.PSVersion)  |  Modo: $Mode  |  Perfil: $profileName  |  GUI: $(-not $SkipGui)"
    Write-Log "Repo: $($DevEnv.Root)"
    if (Test-IsAdmin) { Write-Log -Level Warn 'Ejecutando como administrador: no es necesario; winget pedirá UAC cuando haga falta.' }
}

function Step-PackageManager {
    Write-StepHeader 2 'Gestor de paquetes (winget)'
    if (Test-Command winget) { Write-Log -Level Ok 'winget disponible.' }
    else { throw 'winget no está disponible. Instala "App Installer" desde Microsoft Store y vuelve a ejecutar.' }
}

function Step-SystemPackages {
    Write-StepHeader 3 'Capa 1: paquetes del sistema (winget)'
    Install-WingetPackages -Manifest (Join-Path $DevEnv.Root 'packages\winget.json') -Tier $profileName -SkipGui ([bool]$SkipGui)
    Install-Herdr -SkipGui ([bool]$SkipGui)
}

function Step-Mise {
    Write-StepHeader 4 'Capa 2: mise (CLIs y lenguajes)'
    Install-MiseTools -Tier $profileName
}

function Step-Dotfiles {
    Write-StepHeader 5 'Capa 3: chezmoi (dotfiles)'
    Install-Dotfiles -Mode $Mode -AcceptDefaults ([bool]$Yes)
}

function Step-ClaudeCode {
    Write-StepHeader 6 'Capa 4: Claude Code (CLAUDE.md, settings.json, skills)'
    Install-ClaudeCode -Mode $Mode
    Sync-ClaudeConfig
}

function Step-Vault {
    Write-StepHeader 7 'Vault de Obsidian'
    Sync-Vault
}

function Step-Doctor {
    Write-StepHeader 8 'Diagnóstico (doctor)'
    $doctor = Join-Path $DevEnv.Root 'doctor.ps1'
    if ($DevEnv.DryRun) { Write-Log -Level Dry $doctor; return }
    & $doctor
    if ($LASTEXITCODE -ne 0) { Write-Log -Level Warn 'El diagnóstico encontró errores (revisa arriba).' }
}

function Show-ManualChecklist {
    Write-Log -Level Step 'Pasos manuales pendientes'
    @(
        'gh auth login'
        'claude   (iniciar sesión, si no lo has hecho)'
        'Abrir el vault en Obsidian (carpeta $OBSIDIAN_VAULT)'
        'Obsidian -> Ajustes -> General -> Command line interface: activar'
        'Obsidian -> Complementos comunitarios: desactivar modo restringido e instalar "Git" (Vinzent), Tasks, Kanban, Calendar'
        'Herdr: abrirlo desde el menú Inicio y ejecutar claude dentro'
    ) | ForEach-Object { Write-Log "[ ] $_" }
}

# ---------- Actualizaciones (lib\updates.ps1) ----------
if ($Mode -in 'check', 'upgrade', 'restore') {
    try {
        switch ($Mode) {
            'check'   { Show-Updates $false }
            # Con -File, "a,b" llega como un solo texto.
            'upgrade' { Install-Updates @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
            'restore' { Restore-Updates }
        }
        Write-Log -Level Ok ("Terminado{0}. Log: {1}" -f ($(if ($DryRun) { ' (dry-run, no se cambió nada)' } else { '' })), $DevEnv.LogFile)
        exit 0
    } catch {
        Write-Log -Level Error "$($_.Exception.Message)"
        Write-Log -Level Error "Revisa el log: $($DevEnv.LogFile)"
        exit 1
    }
}

# ---------- Ejecución ----------
try {
    Step-DetectSystem
    Step-PackageManager
    Step-SystemPackages
    Step-Mise
    Step-Dotfiles
    Step-ClaudeCode
    Step-Vault
    Step-Doctor
    Show-ManualChecklist
    Write-Log -Level Ok ("Terminado{0}. Log: {1}" -f ($(if ($DryRun) { ' (dry-run, no se cambió nada)' } else { '' })), $DevEnv.LogFile)
    exit 0   # sin esto queda el código del último programa (p. ej. winget list: "no instalado")
} catch {
    Write-Log -Level Error "$($_.Exception.Message)"
    Write-Log -Level Error "Revisa el log: $($DevEnv.LogFile)"
    exit 1
}
