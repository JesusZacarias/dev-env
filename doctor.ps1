<#
.SYNOPSIS
    Verifica el estado del entorno (Windows). Sólo lee: no cambia nada.
.EXAMPLE
    .\doctor.ps1             # diagnóstico completo
    .\doctor.ps1 -Offline    # sin consultas de red (no hace git fetch del vault)
    .\doctor.ps1 -Json       # resultado en JSON (lo usa el instalador gráfico)
.NOTES
    Sale con código 1 si hay algún error (✖); los avisos (!) no cuentan como error.
#>
[CmdletBinding()]
param([switch]$Offline, [switch]$Json)
$ErrorActionPreference = 'Continue'
# Ejecutado desde el instalador gráfico: la salida va a un pipe y debe ser UTF-8 (tildes, ✔ ✖).
if ($env:DEV_ENV_GUI) { try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { } }

. (Join-Path $PSScriptRoot 'lib\common.ps1')

$script:Count = @{ Ok = 0; Warn = 0; Fail = 0 }
$script:Results = New-Object System.Collections.ArrayList
$script:Section = ''

function Section([string]$Name) { $script:Section = $Name; if (-not $Json) { Write-Log -Level Step $Name } }
function Add-Result([string]$Level, [string]$Message, [string]$Fix) {
    [void]$Results.Add([ordered]@{ section = $Section; level = $Level; message = $Message; fix = $Fix })
    if ($Json) { return }
    $lv = @{ ok = 'Ok'; warn = 'Warn'; fail = 'Error' }[$Level]
    Write-Log -Level $lv $Message
    if ($Fix -and $Level -ne 'ok') { Write-Host "      → $Fix" -ForegroundColor DarkGray }
}
function Pass([string]$m) { Add-Result ok $m ''; $Count.Ok++ }
function Note([string]$m, [string]$fix = '') { Add-Result warn $m $fix; $Count.Warn++ }
function Fail([string]$m, [string]$fix = '') { Add-Result fail $m $fix; $Count.Fail++ }

# Mismo PATH que una terminal nueva (por si se instaló algo en esta sesión).
Update-SessionPath

function Test-Need([string]$Cmd, [string]$Name, [string]$Fix) {
    if (Test-Command $Cmd) {
        $ver = (& $Cmd --version 2>$null | Select-Object -First 1)
        $ver = ([string]$ver -replace ', commit .*$', '').Trim()   # chezmoi: sin hash ni fecha de compilación
        Pass ("$Name" + $(if ($ver) { ": $ver" } else { '' }))
    } else { Fail "${Name}: no encontrado ($Cmd)" $Fix }
}
$rerun = 'Vuelve a ejecutar el instalador (bootstrap.ps1); si sigue fallando, abre una terminal nueva y reintenta.'

Section 'Capa 1: paquetes base'
if ($PSVersionTable.PSVersion.Major -ge 7) { Pass "PowerShell $($PSVersionTable.PSVersion)" }
else { Note "PowerShell $($PSVersionTable.PSVersion): se recomienda pwsh 7" 'winget install --id Microsoft.PowerShell -e' }
Test-Need git 'git' 'winget install --id Git.Git -e'
Test-Need gh 'GitHub CLI' 'winget install --id GitHub.cli -e'
Test-Need mise 'mise' 'winget install --id jdx.mise -e'
Test-Need chezmoi 'chezmoi' 'winget install --id twpayne.chezmoi -e'
if (Test-Path (Join-Path $env:LOCALAPPDATA 'Programs\herdr-app\herdr-app.exe')) { Pass 'Herdr instalado' }
else { Note 'Herdr no está instalado (normal con -SkipGui)' 'irm https://releases.herdr.dev/app/install.ps1 | iex' }
if (Test-Command gh) {
    & gh auth status *> $null
    if ($LASTEXITCODE -eq 0) { Pass 'GitHub CLI con sesión iniciada' }
    else { Note 'GitHub CLI sin sesión' 'Ejecuta: gh auth login  (necesario para clonar y sincronizar repos privados, como el vault)' }
}

Section 'Capa 2: mise (CLIs y lenguajes)'
if (Test-Command mise) {
    Push-Location $HOME
    try { $missing = @(& mise ls --missing 2>$null) } finally { Pop-Location }
    if (-not $missing) { Pass 'Todas las herramientas de mise están instaladas' }
    else { Fail ("Faltan herramientas de mise: " + (($missing | ForEach-Object { ($_ -split '\s+')[0] }) -join ', ')) 'Ejecuta: mise install' }
    $absent = @('rg', 'fd', 'fzf', 'zoxide', 'eza', 'bat', 'lazygit', 'delta', 'jq', 'glow', 'starship', 'node', 'python', 'uv' | Where-Object { -not (Test-Command $_) })
    if (-not $absent) { Pass 'CLIs en el PATH (rg, fd, fzf, bat, node, python, uv…)' }
    else { Fail ("No están en el PATH: " + ($absent -join ', ')) 'Abre una terminal nueva. Si persiste: el PATH de usuario debe incluir %LOCALAPPDATA%\mise\shims (lo añade el instalador).' }
}

Section 'Capa 3: chezmoi (dotfiles)'
if (Test-Command chezmoi) {
    if (Test-Path (Join-Path $HOME '.config\chezmoi\chezmoi.toml')) {
        $pending = @(& chezmoi status 2>$null | Where-Object { $_.Length -ge 2 -and $_[1] -ne 'R' })
        if (-not $pending) { Pass 'Dotfiles al día (chezmoi status vacío)' }
        else { Note ("Dotfiles con diferencias: " + (($pending | ForEach-Object { $_.Substring(3) }) -join ', ')) 'Revisa con: chezmoi diff   y aplica con: chezmoi apply' }
    } else { Fail 'chezmoi sin configurar' $rerun }
}
$pwshProfile = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\profile.ps1'
if ((Test-Path $pwshProfile) -and (Select-String -Path $pwshProfile -SimpleMatch '.config\powershell\profile.ps1' -Quiet)) {
    Pass 'El perfil de pwsh carga ~\.config\powershell\profile.ps1'
} else { Note 'El perfil de PowerShell no carga la configuración de dev-env' $rerun }
if ([Environment]::GetEnvironmentVariable('OBSIDIAN_VAULT', 'User')) { Pass 'OBSIDIAN_VAULT definida para el usuario' }
else { Note 'OBSIDIAN_VAULT no está definida como variable de usuario' 'Ejecuta: chezmoi apply' }

Section 'Capa 4: Claude Code'
Test-Need claude 'Claude Code' 'irm https://claude.ai/install.ps1 | iex   (después abre una terminal nueva)'
if (Test-Command claude) {
    $auth = (& claude auth status 2>$null) -join "`n"
    if ($auth -match '"loggedIn":\s*true') { Pass 'Claude Code con sesión iniciada' }
    else { Note 'Claude Code sin sesión' 'Abre una terminal y ejecuta: claude   (te pedirá iniciar sesión)' }
}
$claudeMd = Join-Path $HOME '.claude\CLAUDE.md'
if ((Test-Path $claudeMd) -and (Get-FileHash $claudeMd).Hash -eq (Get-FileHash (Join-Path $DevEnv.Root 'ai\CLAUDE.md')).Hash) {
    Pass '~\.claude\CLAUDE.md igual al del repo'
} else { Note '~\.claude\CLAUDE.md distinto del repo o ausente' "$rerun Si lo editaste a mano, pasa el cambio a ai\CLAUDE.md del repo." }
$settings = Join-Path $HOME '.claude\settings.json'
if (Test-Path $settings) {
    try { Get-Content $settings -Raw | ConvertFrom-Json | Out-Null; Pass '~\.claude\settings.json es JSON válido' }
    catch { Fail '~\.claude\settings.json no es JSON válido' 'Corrige el archivo o restáuralo desde ~\.dev-env\backups\<fecha>\.claude\settings.json' }
} else { Note '~\.claude\settings.json no existe' $rerun }

Section 'Vault de Obsidian'
$vault = $null
if (Test-Command chezmoi) { try { $vault = ((& chezmoi data --format json 2>$null) -join "`n" | ConvertFrom-Json).vault } catch { } }
if (-not $vault) { $vault = if ($env:OBSIDIAN_VAULT) { $env:OBSIDIAN_VAULT } else { Join-Path $HOME 'obsidian-vault' } }
if (-not (Test-Path $vault)) { Fail "No existe el vault: $vault" $rerun }
elseif (-not (Test-Path (Join-Path $vault '.git'))) {
    Note "El vault no es un repo git (no se sincroniza): $vault" "En la carpeta del vault: git init, git remote add origin <URL>, y haz commit y push"
} else {
    Pass "Vault: $vault"
    if (-not (& git -C $vault remote)) { Note 'El vault no tiene remoto (sólo vive en esta máquina)' "Crea un repo privado en GitHub y ejecuta: git -C `"$vault`" remote add origin <URL>; git -C `"$vault`" push -u origin main" }
    else {
        if (-not $Offline) {
            $env:GIT_TERMINAL_PROMPT = '0'
            & git -C $vault fetch -q *> $null
            if ($LASTEXITCODE -ne 0) { Note 'No se pudo consultar el remoto del vault' 'Revisa la conexión y el acceso: gh auth login' }
            Remove-Item Env:GIT_TERMINAL_PROMPT
        }
        $ab = & git -C $vault rev-list --left-right --count '@{u}...HEAD' 2>$null
        if (-not $ab) { Note 'La rama del vault no sigue a ninguna remota' "Ejecuta: git -C `"$vault`" push -u origin main" }
        else {
            $behind, $ahead = -split $ab
            if ($behind -eq '0' -and $ahead -eq '0') { Pass 'Vault sincronizado con el remoto' }
            else { Note "Vault: $behind commit(s) por bajar, $ahead por subir" 'En Obsidian: Ctrl+P → "Git: Commit-and-sync"' }
        }
    }
    if (& git -C $vault status --porcelain) { Note 'El vault tiene cambios sin commit' 'En Obsidian: Ctrl+P → "Git: Commit-and-sync" (o configura el auto commit-and-sync del plugin Git)' }
}

$summary = [ordered]@{ ok = $Count.Ok; warn = $Count.Warn; fail = $Count.Fail }
if ($Json) {
    [ordered]@{ summary = $summary; items = $Results } | ConvertTo-Json -Depth 5
} else {
    Section 'Resumen'
    $msg = "$($Count.Ok) correctos, $($Count.Warn) avisos, $($Count.Fail) errores"
    if ($Count.Fail -gt 0) { Write-Log -Level Error $msg }
    elseif ($Count.Warn -gt 0) { Write-Log -Level Warn $msg } else { Write-Log -Level Ok $msg }
}
exit ([int]($Count.Fail -gt 0))
