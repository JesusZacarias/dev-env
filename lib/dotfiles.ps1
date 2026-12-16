# lib/dotfiles.ps1 — Capa 3 en Windows: dotfiles con chezmoi. Requiere lib\common.ps1.

function Install-Dotfiles {
    param([string]$Mode = 'install', [bool]$AcceptDefaults = $false)

    if (-not (Test-Command chezmoi)) {
        if ($DevEnv.DryRun) { Write-Log -Level Dry 'chezmoi aún no está instalado (lo instala la capa 1).'; return }
        throw 'chezmoi no está instalado: revisa la capa 1.'
    }

    # Valores por defecto para las preguntas de `chezmoi init` (tu nombre/email actuales de git).
    # Si ya vienen definidas (p. ej. desde el instalador gráfico), se respetan.
    if (-not $env:DEV_ENV_GIT_NAME) { $env:DEV_ENV_GIT_NAME = (git config --global user.name) 2>$null }
    if (-not $env:DEV_ENV_GIT_EMAIL) { $env:DEV_ENV_GIT_EMAIL = (git config --global user.email) 2>$null }

    $cfg = Join-Path $HOME '.config\chezmoi\chezmoi.toml'
    $initArgs = @('init', '--source', $DevEnv.Root)
    if ($AcceptDefaults) { $initArgs += '--promptDefaults' }

    if ($DevEnv.DryRun) {
        if (-not (Test-Path $cfg)) {
            Write-Log -Level Dry "chezmoi $($initArgs -join ' ')   (preguntará nombre, email y ruta del vault)"
            Write-Log -Level Dry 'respaldar archivos que cambien y chezmoi apply'
        } else {
            Write-Log 'Cambios que aplicaría chezmoi (chezmoi diff):'
            & chezmoi diff --no-pager 2>&1 | ForEach-Object { Write-Host "    $_" }
        }
    } else {
        # 1. init: genera ~/.config/chezmoi/chezmoi.toml (pregunta sólo la primera vez).
        #    Se ejecuta sin capturar la salida para que las preguntas se vean.
        Write-Log "> chezmoi $($initArgs -join ' ')"
        & chezmoi @initArgs
        if ($LASTEXITCODE -ne 0) { throw "chezmoi init terminó con código $LASTEXITCODE" }

        # 2. Respaldar cada archivo existente que chezmoi va a modificar.
        foreach ($line in (& chezmoi status 2>$null)) {
            if ($line.Length -lt 4 -or $line[1] -eq 'R') { continue }   # R = script, no es archivo
            Backup-Item (Join-Path $HOME $line.Substring(3))
        }

        # 3. Aplicar (--force: ya respaldamos lo que había).
        Invoke-Native chezmoi @('apply', '--force')
    }

    # 4. Enlazar el perfil de pwsh 7 (válido para todas sus variantes) con el gestionado por chezmoi.
    $pwshProfile = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\profile.ps1'
    Add-LineToFile $pwshProfile '. "$HOME\.config\powershell\profile.ps1"'

    # 5. PSFzf: Ctrl+R / Ctrl+T con fzf en PowerShell.
    if (-not (Get-Module -ListAvailable PSFzf)) {
        Invoke-Step 'Instalar módulo PSFzf (PSGallery, usuario actual)' {
            Install-PSResource -Name PSFzf -Repository PSGallery -Scope CurrentUser -TrustRepository -Quiet
        }
    } elseif ($Mode -eq 'update') {
        Invoke-Step 'Actualizar módulo PSFzf' { Update-PSResource -Name PSFzf -Repository PSGallery -Scope CurrentUser -TrustRepository -Quiet }
    } else { Write-Log 'Módulo PSFzf presente.' }
}
