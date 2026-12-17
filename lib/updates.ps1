# lib/updates.ps1 — Buscar, instalar y deshacer actualizaciones en Windows. Requiere common, packages y mise (.ps1).
# Equivale a lib/updates.sh. Sólo mira lo que gestiona dev-env: las herramientas de mise.toml y packages\winget.json.

$script:WINGET_NOTHING = @(0, $WINGET_NO_UPDATE, $WINGET_NOT_FOUND)

function Get-MisePrevious([string]$Name) { Join-Path (Join-Path $DevEnv.Home 'mise-previous') $Name }
function Test-SameFile([string]$A, [string]$B) {
    (Test-Path $A) -and (Test-Path $B) -and ((Get-FileHash $A).Hash -eq (Get-FileHash $B).Hash)
}

# Nombres de la sección [tools] de mise.toml.
function Get-MiseToolNames {
    $in = $false
    foreach ($l in Get-Content (Join-Path $DevEnv.Root 'mise.toml') -Encoding UTF8) {
        if ($l -match '^\[') { $in = $l -match '^\[tools\]'; continue }
        if ($in -and $l -match '^"?([^"#\s=]+)"?\s*=') { $matches[1] }
    }
}

function New-Update($Id, $Name, $Kind, $Current, $Latest) {
    [pscustomobject]@{ id = $Id; name = $Name; kind = $Kind; current = [string]$Current; latest = [string]$Latest }
}

function Find-MiseUpdates {
    if (-not (Test-Command mise)) { throw 'mise no está instalado: ejecuta antes la instalación.' }
    $errFile = [IO.Path]::GetTempFileName()
    $env:MISE_TRUSTED_CONFIG_PATHS = $DevEnv.Root
    $ErrorActionPreference = 'Continue'   # en 5.1, stderr de un .exe no debe abortar (sólo afecta a esta función)
    Push-Location $DevEnv.Root
    try {
        $raw = (& mise outdated --bump --json 2>$errFile) -join "`n"
        $code = $LASTEXITCODE
        $errText = [string](Get-Content $errFile -Raw -Encoding UTF8)
    } finally { Pop-Location; Remove-Item $errFile -ErrorAction SilentlyContinue }
    if ($code -ne 0) { throw "mise no pudo buscar versiones (código $code)." }
    $names = @(Get-MiseToolNames)
    if ($raw.Trim()) {
        foreach ($p in ($raw | ConvertFrom-Json).PSObject.Properties) {
            $t = $p.Value
            if ($t.bump -and $names -contains $t.name) {
                New-Update $t.name $t.name 'mise' $(if ($t.current) { $t.current } else { '-' }) $t.bump
            }
        }
    }
    # Sin red, mise sólo avisa y sale con 0: no hay que confundirlo con "todo al día".
    if ($errText -match 'Remote versions cannot be fetched') { throw 'mise no pudo consultar algunas herramientas (¿red o límite de GitHub?).' }
}

function Find-WingetUpdates {
    if (-not (Test-Command winget)) { throw 'winget no está disponible.' }
    $out = @(& winget upgrade --source winget --accept-source-agreements --disable-interactivity)
    if ($WINGET_NOTHING -notcontains $LASTEXITCODE) { throw "winget no pudo buscar actualizaciones (código $LASTEXITCODE)." }
    $all = (Get-Content (Join-Path $DevEnv.Root 'packages\winget.json') -Raw -Encoding UTF8 | ConvertFrom-Json).packages
    foreach ($p in $all) {
        if ($p.PSObject.Properties['enabled'] -and -not $p.enabled) { continue }
        # La tabla cambia con el idioma, pero siempre lleva: <id> <versión> <disponible>
        $rx = "(^|\s)$([regex]::Escape($p.id))\s+((?:[<>] )?\S+)\s+(\S+)"
        foreach ($l in $out) { if ($l -match $rx) { New-Update $p.id $p.name 'winget' $matches[2] $matches[3]; break } }
    }
}

# Devuelve @{ items; errors }: con errores, la lista puede estar incompleta.
function Find-Updates {
    $items = @(); $errors = @()
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        $null = Invoke-WebRequest https://github.com -Method Head -TimeoutSec 8 -UseBasicParsing
    } catch { return @{ items = @(); errors = @('Sin conexión a Internet.') } }
    foreach ($find in 'Find-MiseUpdates', 'Find-WingetUpdates') {
        try { & $find | ForEach-Object { $items += $_ } } catch { $errors += $_.Exception.Message }
    }
    @{ items = $items; errors = $errors }
}

# Lista las actualizaciones; no cambia nada. -Json: para el instalador gráfico.
function Show-Updates([bool]$AsJson) {
    if ($AsJson) {
        $r = Find-Updates
        [Console]::Out.WriteLine((ConvertTo-Json @{ items = @($r.items); errors = @($r.errors) } -Depth 4 -Compress))
        return
    }
    Write-Log -Level Step 'Buscar actualizaciones'
    $r = Find-Updates
    foreach ($u in $r.items) { Write-Log "$($u.id)  $($u.current) -> $($u.latest)  ($($u.kind))" }
    if ($r.items) { Write-Log 'Instalar todo: .\bootstrap.ps1 -Mode upgrade   ·   sólo algunas: -Only nombre1,nombre2' }
    elseif (-not $r.errors) { Write-Log -Level Ok 'Todo está al día.' }
    if ($r.errors) {
        foreach ($e in $r.errors) { Write-Log -Level Warn $e }
        throw 'La búsqueda está incompleta.'
    }
}

function Copy-MiseConfig {
    Install-ConfigFile (Join-Path $DevEnv.Root 'mise.toml') (Join-Path $HOME '.config\mise\config.toml')
}

function Invoke-UpdateDoctor([string]$Title) {
    Write-Log -Level Step $Title
    $doctor = Join-Path $DevEnv.Root 'doctor.ps1'
    if ($DevEnv.DryRun) { Write-Log -Level Dry $doctor; return }
    if ($env:DEV_ENV_GUI) { Write-Log 'Lo ejecuta el instalador gráfico al terminar.'; return }
    & $doctor
    if ($LASTEXITCODE -ne 0) { Write-Log -Level Warn 'El diagnóstico encontró errores (revisa arriba).' }
}

# $Only: ids elegidos; vacío = todo.
function Install-Updates([string[]]$Only) {
    $failed = @()
    $toml = Join-Path $DevEnv.Root 'mise.toml'
    Write-Log -Level Step '[1/3] CLIs y lenguajes (mise)'
    $r = Find-Updates
    foreach ($e in $r.errors) { Write-Log -Level Warn $e }
    if ($r.errors -and -not $r.items) { throw 'No se pudo buscar actualizaciones.' }
    foreach ($id in $Only) { if (@($r.items | ForEach-Object { $_.id }) -notcontains $id) { Write-Log -Level Warn "${id}: sin actualización pendiente." } }
    $todo = @($r.items | Where-Object { -not $Only -or $Only -contains $_.id })

    $mise = @($todo | Where-Object { $_.kind -eq 'mise' })
    if ($mise) {
        Backup-Item $toml
        $prev = { param($name) Invoke-Step "Guardar versiones: $(Get-MisePrevious $name)" {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent (Get-MisePrevious $name)) | Out-Null
            Copy-Item $toml (Get-MisePrevious $name) -Force } }
        & $prev 'before.toml'; & $prev 'after.toml'
        $env:MISE_YES = '1'; $env:MISE_TRUSTED_CONFIG_PATHS = $DevEnv.Root
        Push-Location $DevEnv.Root
        try {
            foreach ($u in $mise) {
                Write-Log "$($u.name): $($u.current) -> $($u.latest)"
                $hash = (Get-FileHash $toml).Hash
                try {
                    Invoke-Native mise @('upgrade', '--bump', '--pin', $u.id)
                    if (-not $DevEnv.DryRun) {
                        if ((Get-FileHash $toml).Hash -eq $hash) { throw 'mise no cambió la versión.' }
                        Write-Log -Level Ok "$($u.name) actualizado."
                    }
                } catch { Write-Log -Level Error "$($u.name): $($_.Exception.Message)"; $failed += $u.name }
                & $prev 'after.toml'
            }
            Copy-MiseConfig
            Invoke-Native mise @('reshim')
        } finally { Pop-Location; Remove-Item Env:MISE_YES -ErrorAction SilentlyContinue }
    } else { Write-Log 'Nada que actualizar.' }

    Write-Log -Level Step '[2/3] Apps (winget)'
    # PowerShell, al final: actualizarlo puede cerrar el pwsh que ejecuta este script.
    $apps = @($todo | Where-Object { $_.kind -eq 'winget' } | Sort-Object { $_.id -eq 'Microsoft.PowerShell' })
    foreach ($u in $apps) {
        Write-Log "$($u.name): $($u.current) -> $($u.latest)"
        try {
            Invoke-Native winget (@('upgrade', '--id', $u.id) + $WingetCommon) -OkCodes 0, $WINGET_NO_UPDATE
            if (-not $DevEnv.DryRun) { Write-Log -Level Ok "$($u.name) actualizado." }
        } catch { Write-Log -Level Error "$($u.name): $($_.Exception.Message)"; $failed += $u.name }
    }
    if (-not $apps) { Write-Log 'Nada que actualizar.' }
    Update-SessionPath

    Invoke-UpdateDoctor '[3/3] Diagnóstico (doctor)'
    if (-not $DevEnv.DryRun -and (Test-Command git) -and (& git -C $DevEnv.Root status --porcelain mise.toml 2>$null)) {
        Write-Log 'mise.toml ha cambiado: haz commit y push para que tus otros equipos reciban estas versiones.'
        Write-Log 'Si algo de mise no funciona: .\bootstrap.ps1 -Mode restore'
    }
    if ($failed) { throw "No se actualizaron: $($failed -join ', ')" }
}

# Vuelve a las versiones de mise anteriores a la última actualización.
function Restore-Updates {
    $toml = Join-Path $DevEnv.Root 'mise.toml'; $before = Get-MisePrevious 'before.toml'
    Write-Log -Level Step '[1/2] Volver a las versiones anteriores (mise)'
    if (-not (Test-Path $before)) { throw 'No hay versiones anteriores guardadas.' }
    if (Test-SameFile $before $toml) { Write-Log -Level Ok 'mise.toml ya tiene las versiones anteriores.' }
    else {
        # Si mise.toml cambió después (git pull, edición a mano), restaurarlo entero perdería esos cambios.
        if (-not (Test-SameFile (Get-MisePrevious 'after.toml') $toml)) { throw "mise.toml ha cambiado desde la última actualización. Compáralo a mano con $before" }
        Backup-Item $toml
        Invoke-Step "Copiar $before -> $toml" { Copy-Item $before $toml -Force }
    }
    Copy-MiseConfig
    $env:MISE_YES = '1'; $env:MISE_TRUSTED_CONFIG_PATHS = $DevEnv.Root
    Push-Location $DevEnv.Root
    try { Invoke-Native mise @('install'); Invoke-Native mise @('reshim') }
    finally { Pop-Location; Remove-Item Env:MISE_YES -ErrorAction SilentlyContinue }
    Invoke-UpdateDoctor '[2/2] Diagnóstico (doctor)'
}
