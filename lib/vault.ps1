# lib/vault.ps1 — Vault de Obsidian en Windows. Requiere lib\common.ps1.
#
# La ruta y la URL salen de las respuestas de `chezmoi init` (claves vault y vault_repo):
#   - el vault ya es un repo git  -> git pull (si tiene remoto)
#   - no existe y hay URL         -> git clone (si el remoto está vacío, se siembra con la plantilla)
#   - no existe y no hay URL      -> se crea desde vault-template\ como repo git nuevo
#   - existe pero no es repo git  -> no se toca

function Get-VaultConfig {
    $data = $null
    if (Test-Command chezmoi) {
        try { $data = (& chezmoi data --format json 2>$null) -join "`n" | ConvertFrom-Json } catch { }
    }
    $dir = if ($data.vault) { $data.vault } elseif ($env:OBSIDIAN_VAULT) { $env:OBSIDIAN_VAULT } else { Join-Path $HOME 'obsidian-vault' }
    [pscustomobject]@{ Dir = $dir; Repo = [string]$data.vault_repo }
}

# Copia la plantilla al vault y hace el primer commit.
function Initialize-VaultFromTemplate([string]$Dir) {
    $template = Join-Path $DevEnv.Root 'vault-template'
    Invoke-Step "Copiar la plantilla $template -> $Dir" {
        New-Item -ItemType Directory -Force -Path $Dir | Out-Null
        Get-ChildItem -Force $template | Copy-Item -Destination $Dir -Recurse -Force
    }
    if (-not (Test-Path (Join-Path $Dir '.git'))) { Invoke-Native git @('-C', $Dir, 'init', '-b', 'main') }
    Invoke-Native git @('-C', $Dir, 'add', '-A')
    Invoke-Native git @('-C', $Dir, 'commit', '-m', 'Vault inicial (plantilla de dev-env)')
}

function Sync-Vault {
    $cfg = Get-VaultConfig
    $dir = $cfg.Dir; $repo = $cfg.Repo
    Write-Log ("Vault: $dir" + $(if ($repo) { "  |  remoto: $repo" } else { '' }))

    if (Test-Path (Join-Path $dir '.git')) {
        $remote = & git -C $dir remote
        if (-not $remote) {
            if ($repo) {
                Invoke-Native git @('-C', $dir, 'remote', 'add', 'origin', $repo)
                Write-Log "Remoto añadido. Para subir el vault: git -C `"$dir`" push -u origin main"
            } else { Write-Log 'El vault no tiene remoto: nada que actualizar.' }
        } else {
            try { Invoke-Native git @('-C', $dir, 'pull', '--ff-only', '--autostash') }
            catch { Write-Log -Level Warn "No se pudo actualizar el vault (¿cambios divergentes?). Resuélvelo a mano con git en $dir." }
        }
    } elseif ((Test-Path $dir) -and (Get-ChildItem -Force $dir | Select-Object -First 1)) {
        Write-Log -Level Warn "$dir existe pero no es un repo git: no lo toco. Para sincronizarlo: git init y añade un remoto."
    } elseif ($repo) {
        try { Invoke-Native git @('clone', $repo, $dir) }
        catch { throw "No se pudo clonar $repo (¿acceso? prueba: gh auth login)." }
        if (-not $DevEnv.DryRun) {
            & git -C $dir rev-parse -q --verify HEAD *> $null
            if ($LASTEXITCODE -ne 0) {
                Write-Log 'El remoto está vacío: se siembra con la plantilla.'
                Initialize-VaultFromTemplate $dir
                Write-Log "Para subirlo: git -C `"$dir`" push -u origin main"
            }
        }
    } else {
        Write-Log "Crear vault nuevo desde la plantilla en $dir"
        Initialize-VaultFromTemplate $dir
    }
}
