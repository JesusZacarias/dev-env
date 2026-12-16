# lib/claude.ps1 — Capa 4 en Windows: Claude Code y sincronización ai\ -> ~\.claude\. Requiere lib\common.ps1.
#
# Qué se sincroniza:
#   ai\CLAUDE.md      -> ~\.claude\CLAUDE.md      (se reemplaza, con respaldo si cambia)
#   ai\settings.json  -> ~\.claude\settings.json  (se FUSIONA: lo del repo gana, lo local se conserva)
#   ai\skills\<x>\    -> ~\.claude\skills\<x>\    (archivo a archivo; tus otras skills no se tocan)
#   ai\templates\     -> ~\.claude\templates\

$script:ClaudeHome = Join-Path $HOME '.claude'

function Install-ClaudeCode {
    param([string]$Mode = 'install')
    Add-UserPath (Join-Path $HOME '.local\bin')   # el instalador nativo deja aquí claude.exe

    if (-not (Test-Command claude)) {
        Invoke-Step 'Instalar Claude Code (instalador oficial: irm https://claude.ai/install.ps1 | iex)' {
            Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression
            if (-not (Test-Command claude)) { throw "Claude Code se instaló pero 'claude' no está en el PATH (~\.local\bin)." }
            Write-Log -Level Ok "Claude Code instalado: $(claude --version)"
        }
    } elseif ($Mode -eq 'update') {
        Invoke-Native claude @('update')
    } else {
        Write-Log -Level Ok "Claude Code presente: $(claude --version) (se actualiza solo)."
    }
}

# Fusión recursiva: objetos se mezclan, listas se unen sin duplicar, el resto gana el repo.
function Merge-JsonValue($Local, $Repo) {
    if ($Local -is [System.Collections.IDictionary] -and $Repo -is [System.Collections.IDictionary]) {
        foreach ($k in @($Repo.Keys)) { $Local[$k] = Merge-JsonValue $Local[$k] $Repo[$k] }
        return $Local
    }
    if ($Local -is [System.Collections.IList] -and $Repo -is [System.Collections.IList]) {
        $out = [System.Collections.ArrayList]@($Local)
        foreach ($v in $Repo) {
            $j = $v | ConvertTo-Json -Depth 32 -Compress
            if (-not ($out | Where-Object { ($_ | ConvertTo-Json -Depth 32 -Compress) -eq $j })) { [void]$out.Add($v) }
        }
        return , $out.ToArray()
    }
    return $Repo
}

function Merge-ClaudeSettings {
    $src = Join-Path $DevEnv.Root 'ai\settings.json'
    $dest = Join-Path $ClaudeHome 'settings.json'
    if (-not (Test-Path $src)) { return }
    if (-not (Test-Path $dest)) { Install-ConfigFile $src $dest; return }

    try { $local = Get-Content $dest -Raw | ConvertFrom-Json -AsHashtable }
    catch { throw "No se pudo leer $dest (¿JSON inválido?): $($_.Exception.Message)" }
    $repo = Get-Content $src -Raw | ConvertFrom-Json -AsHashtable
    $before = $local | ConvertTo-Json -Depth 32 -Compress
    $merged = Merge-JsonValue $local $repo
    if (($merged | ConvertTo-Json -Depth 32 -Compress) -eq $before) { Write-Log "Sin cambios: $dest"; return }

    Backup-Item $dest
    Invoke-Step "Fusionar $src en $dest" {
        # UTF-8 sin BOM: Claude Code espera JSON plano.
        [IO.File]::WriteAllText($dest, ($merged | ConvertTo-Json -Depth 32) + "`n", [Text.UTF8Encoding]::new($false))
    }
}

# Copia cada archivo (menos .gitkeep) de una carpeta del repo a su destino, con respaldo si cambia.
function Sync-ClaudeDir([string]$Source, [string]$Destination) {
    if (-not (Test-Path $Source)) { return }
    $root = (Resolve-Path $Source).Path
    Get-ChildItem $root -Recurse -File | Where-Object Name -ne '.gitkeep' | ForEach-Object {
        Install-ConfigFile $_.FullName (Join-Path $Destination $_.FullName.Substring($root.Length).TrimStart('\'))
    }
}

function Sync-ClaudeConfig {
    $md = Join-Path $DevEnv.Root 'ai\CLAUDE.md'
    if (Test-Path $md) { Install-ConfigFile $md (Join-Path $ClaudeHome 'CLAUDE.md') }
    Merge-ClaudeSettings
    Sync-ClaudeDir (Join-Path $DevEnv.Root 'ai\skills') (Join-Path $ClaudeHome 'skills')
    Sync-ClaudeDir (Join-Path $DevEnv.Root 'ai\templates') (Join-Path $ClaudeHome 'templates')
}
