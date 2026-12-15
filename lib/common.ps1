# lib/common.ps1 — Funciones comunes para bootstrap.ps1 y doctor.ps1 (Windows).
# Compatible con Windows PowerShell 5.1 y PowerShell 7.
# Uso: . (Join-Path $PSScriptRoot 'lib\common.ps1')

$script:DevEnv = @{
    Root    = Split-Path -Parent $PSScriptRoot          # raíz del repo dev-env
    Home    = Join-Path $HOME '.dev-env'                # logs y respaldos
    Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'        # marca única de esta ejecución
    DryRun  = $false
    LogFile = $null
}

# ---------- Log ----------

function Initialize-DevEnvLog {
    param([string]$Name = 'bootstrap')
    $dir = Join-Path $DevEnv.Home 'logs'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $DevEnv.LogFile = Join-Path $dir ("{0}-{1}.log" -f $Name, $DevEnv.Stamp)
    Write-Log "Log: $($DevEnv.LogFile)"
}

function Add-LogLine {
    param([string]$Line)
    if ($DevEnv.LogFile) { Add-Content -Path $DevEnv.LogFile -Value $Line -Encoding UTF8 }
}

function Write-Log {
    param(
        [Parameter(Mandatory, Position = 0)][AllowEmptyString()][string]$Message,
        [ValidateSet('Info', 'Ok', 'Warn', 'Error', 'Step', 'Dry')][string]$Level = 'Info'
    )
    $style = @{
        Info  = @('   ', 'Gray')
        Ok    = @(' ✔ ', 'Green')
        Warn  = @(' ! ', 'Yellow')
        Error = @(' ✖ ', 'Red')
        Step  = @('==>', 'Cyan')
        Dry   = @('[dry-run]', 'DarkCyan')
    }[$Level]
    Write-Host "$($style[0]) $Message" -ForegroundColor $style[1]
    Add-LogLine ("{0} [{1}] {2}" -f (Get-Date -Format 'HH:mm:ss'), $Level.ToUpper(), $Message)
}

# ---------- Ejecución (respeta -DryRun) ----------

# Ejecuta un bloque de PowerShell; en dry-run sólo describe lo que haría.
function Invoke-Step {
    param(
        [Parameter(Mandatory)][string]$Description,
        [Parameter(Mandatory)][scriptblock]$Action
    )
    if ($DevEnv.DryRun) { Write-Log -Level Dry $Description; return }
    Write-Log $Description
    & $Action
}

# Ejecuta un programa externo, registra su salida y falla si el código de salida no es válido.
function Invoke-Native {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$ArgumentList = @(),
        [int[]]$OkCodes = @(0)
    )
    $cmd = (@($FilePath) + $ArgumentList) -join ' '
    if ($DevEnv.DryRun) { Write-Log -Level Dry $cmd; return }
    Write-Log "> $cmd"
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'   # en 5.1, stderr de un .exe no debe abortar el script
    try {
        & $FilePath @ArgumentList 2>&1 | ForEach-Object { $l = "$_"; Write-Host "    $l"; Add-LogLine "    $l" }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    if ($OkCodes -notcontains $code) { throw "'$cmd' terminó con código $code" }
}

# ---------- Utilidades ----------

function Test-Command {
    param([Parameter(Mandatory)][string]$Name)
    [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-OSInfo {
    $arch = switch ($env:PROCESSOR_ARCHITECTURE) { 'AMD64' { 'x64' } 'ARM64' { 'arm64' } default { $env:PROCESSOR_ARCHITECTURE } }
    $os = Get-CimInstance Win32_OperatingSystem
    [pscustomobject]@{ Os = 'windows'; Name = $os.Caption; Version = $os.Version; Arch = $arch }
}

# Recarga el PATH desde el registro (tras instalar con winget no hace falta abrir otra terminal).
function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user"
}

# Añade una carpeta al PATH del usuario (persistente) y a la sesión actual. Idempotente.
function Add-UserPath {
    param([Parameter(Mandatory)][string]$Dir, [switch]$Prepend)
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $parts = @($user -split ';' | Where-Object { $_ })
    if ($parts -contains $Dir) { Write-Log "PATH de usuario ya contiene $Dir"; return }
    Invoke-Step "Añadir al PATH de usuario: $Dir" {
        $new = if ($Prepend) { @($Dir) + $parts } else { $parts + @($Dir) }
        [Environment]::SetEnvironmentVariable('Path', ($new -join ';'), 'User')
        $env:Path = if ($Prepend) { "$Dir;$env:Path" } else { "$env:Path;$Dir" }
    }
}

# Asegura que un archivo contenga una línea exacta (la añade al final, con respaldo previo).
function Add-LineToFile {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Line)
    if ((Test-Path $Path) -and ((Get-Content $Path -Raw) -match [regex]::Escape($Line))) {
        Write-Log "Ya enlazado: $Path"; return
    }
    Backup-Item $Path
    Invoke-Step "Añadir a ${Path}: $Line" {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
        Add-Content -Path $Path -Value "`n# dev-env`n$Line" -Encoding UTF8
    }
}

# Copia un archivo de config del repo a su destino; si el destino existe y es distinto, lo respalda antes.
function Install-ConfigFile {
    param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination)
    if ((Test-Path $Destination) -and ((Get-FileHash $Source).Hash -eq (Get-FileHash $Destination).Hash)) {
        Write-Log "Sin cambios: $Destination"; return
    }
    Backup-Item $Destination
    Invoke-Step "Copiar $Source -> $Destination" {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Destination) | Out-Null
        Copy-Item -Path $Source -Destination $Destination -Force
    }
}

# Copia un archivo/carpeta a ~/.dev-env/backups/<stamp>/ conservando su ruta relativa a $HOME.
function Backup-Item {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path $Path)) { return }
    $full = (Resolve-Path $Path).Path
    $rel = if ($full.StartsWith($HOME, [StringComparison]::OrdinalIgnoreCase)) { $full.Substring($HOME.Length).TrimStart('\', '/') } else { $full -replace ':', '' }
    $dest = Join-Path (Join-Path $DevEnv.Home "backups\$($DevEnv.Stamp)") $rel
    Invoke-Step "Respaldo: $full -> $dest" {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
        Copy-Item -Path $full -Destination $dest -Recurse -Force
    }
}
