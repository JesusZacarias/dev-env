<#
.SYNOPSIS
    Verifica el estado del entorno (Windows). Sólo lee: no cambia nada.
.EXAMPLE
    .\doctor.ps1             # diagnóstico completo
    .\doctor.ps1 -Offline    # sin consultas de red (no hace git fetch del vault)
.NOTES
    Sale con código 1 si hay algún error (✖); los avisos (!) no cuentan como error.
#>
[CmdletBinding()]
param([switch]$Offline)
$ErrorActionPreference = 'Continue'

. (Join-Path $PSScriptRoot 'lib\common.ps1')

$script:Count = @{ Ok = 0; Warn = 0; Fail = 0 }
function Pass([string]$m) { Write-Log -Level Ok $m; $Count.Ok++ }
function Note([string]$m) { Write-Log -Level Warn $m; $Count.Warn++ }
function Fail([string]$m) { Write-Log -Level Error $m; $Count.Fail++ }

# Mismo PATH que una terminal nueva (por si se instaló algo en esta sesión).
Update-SessionPath

function Test-Need([string]$Cmd, [string]$Name, [switch]$WarnOnly) {
    if (Test-Command $Cmd) {
        $ver = (& $Cmd --version 2>$null | Select-Object -First 1)
        Pass ("$Name" + $(if ($ver) { ": $ver" } else { '' }))
    } elseif ($WarnOnly) { Note "${Name}: no encontrado ($Cmd)" }
    else { Fail "${Name}: no encontrado ($Cmd)" }
}

Write-Log -Level Step 'Capa 1: paquetes base'
if ($PSVersionTable.PSVersion.Major -ge 7) { Pass "PowerShell $($PSVersionTable.PSVersion)" } else { Note "PowerShell $($PSVersionTable.PSVersion): usa pwsh 7" }
Test-Need git 'git'
Test-Need gh 'GitHub CLI'
Test-Need mise 'mise'
Test-Need chezmoi 'chezmoi'
if (Test-Command gh) {
    & gh auth status *> $null
    if ($LASTEXITCODE -eq 0) { Pass 'GitHub CLI con sesión iniciada' } else { Note 'GitHub CLI sin sesión: ejecuta gh auth login' }
}

Write-Log -Level Step 'Capa 2: mise (CLIs y lenguajes)'
if (Test-Command mise) {
    Push-Location $HOME
    try { $missing = (& mise ls --missing 2>$null) } finally { Pop-Location }
    if (-not $missing) { Pass 'Todas las herramientas de mise están instaladas' }
    else { Fail 'Faltan herramientas de mise (arregla con: mise install):'; $missing | ForEach-Object { Write-Host "      $_" } }
    $before = $Count.Fail
    foreach ($t in 'rg', 'fd', 'fzf', 'zoxide', 'eza', 'bat', 'lazygit', 'delta', 'jq', 'glow', 'starship', 'node', 'python', 'uv') {
        if (-not (Test-Command $t)) { Fail "$t no está en el PATH (¿shims de mise en el PATH de usuario?)" }
    }
    if ($Count.Fail -eq $before) { Pass 'CLIs en el PATH (rg, fd, fzf, bat, node, python, uv…)' }
}

Write-Log -Level Step 'Capa 3: chezmoi (dotfiles)'
if (Test-Command chezmoi) {
    if (Test-Path (Join-Path $HOME '.config\chezmoi\chezmoi.toml')) {
        $pending = @(& chezmoi status 2>$null | Where-Object { $_.Length -ge 2 -and $_[1] -ne 'R' })
        if (-not $pending) { Pass 'Dotfiles al día (chezmoi status vacío)' }
        else { Note 'Dotfiles con diferencias (revisa: chezmoi diff; aplica: chezmoi apply):'; $pending | ForEach-Object { Write-Host "      $_" } }
    } else { Fail 'chezmoi sin configurar: ejecuta el bootstrap' }
}
$pwshProfile = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\profile.ps1'
if ((Test-Path $pwshProfile) -and (Select-String -Path $pwshProfile -SimpleMatch '.config\powershell\profile.ps1' -Quiet)) {
    Pass 'El perfil de pwsh carga ~\.config\powershell\profile.ps1'
} else { Note "El perfil de pwsh ($pwshProfile) no carga ~\.config\powershell\profile.ps1" }
if ([Environment]::GetEnvironmentVariable('OBSIDIAN_VAULT', 'User')) { Pass 'OBSIDIAN_VAULT definida para el usuario' }
else { Note 'OBSIDIAN_VAULT no está definida como variable de usuario (chezmoi apply)' }

Write-Log -Level Step 'Capa 4: Claude Code'
Test-Need claude 'Claude Code'
if (Test-Command claude) {
    $auth = (& claude auth status 2>$null) -join "`n"
    if ($auth -match '"loggedIn":\s*true') { Pass 'Claude Code con sesión iniciada' } else { Note 'Claude Code sin sesión: ejecuta claude' }
}
$claudeMd = Join-Path $HOME '.claude\CLAUDE.md'
if ((Test-Path $claudeMd) -and (Get-FileHash $claudeMd).Hash -eq (Get-FileHash (Join-Path $DevEnv.Root 'ai\CLAUDE.md')).Hash) {
    Pass '~\.claude\CLAUDE.md igual al del repo'
} else { Note '~\.claude\CLAUDE.md distinto del repo o ausente (se sincroniza con el bootstrap)' }
$settings = Join-Path $HOME '.claude\settings.json'
if (Test-Path $settings) {
    try { Get-Content $settings -Raw | ConvertFrom-Json | Out-Null; Pass '~\.claude\settings.json es JSON válido' }
    catch { Fail '~\.claude\settings.json no es JSON válido' }
} else { Note '~\.claude\settings.json no existe' }

Write-Log -Level Step 'Vault de Obsidian'
$vault = $null
if (Test-Command chezmoi) { try { $vault = ((& chezmoi data --format json 2>$null) -join "`n" | ConvertFrom-Json).vault } catch { } }
if (-not $vault) { $vault = if ($env:OBSIDIAN_VAULT) { $env:OBSIDIAN_VAULT } else { Join-Path $HOME 'obsidian-vault' } }
if (-not (Test-Path $vault)) { Fail "No existe el vault: $vault" }
elseif (-not (Test-Path (Join-Path $vault '.git'))) { Note "El vault no es un repo git (no se sincroniza): $vault" }
else {
    Pass "Vault: $vault"
    if (-not (& git -C $vault remote)) { Note 'El vault no tiene remoto' }
    else {
        if (-not $Offline) {
            $env:GIT_TERMINAL_PROMPT = '0'
            & git -C $vault fetch -q *> $null
            if ($LASTEXITCODE -ne 0) { Note 'No se pudo consultar el remoto del vault (¿red/acceso?)' }
            Remove-Item Env:GIT_TERMINAL_PROMPT
        }
        $ab = & git -C $vault rev-list --left-right --count '@{u}...HEAD' 2>$null
        if (-not $ab) { Note 'La rama del vault no sigue a ninguna remota (git push -u origin main)' }
        else {
            $behind, $ahead = -split $ab
            if ($behind -eq '0' -and $ahead -eq '0') { Pass 'Vault sincronizado con el remoto' }
            else { Note "Vault: $behind commit(s) por bajar, $ahead por subir" }
        }
    }
    if (& git -C $vault status --porcelain) { Note 'El vault tiene cambios sin commit' }
}

Write-Log -Level Step 'Resumen'
$msg = "$($Count.Ok) correctos, $($Count.Warn) avisos, $($Count.Fail) errores"
if ($Count.Fail -gt 0) { Write-Log -Level Error $msg; exit 1 }
elseif ($Count.Warn -gt 0) { Write-Log -Level Warn $msg } else { Write-Log -Level Ok $msg }
exit 0
