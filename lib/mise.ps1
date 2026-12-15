# lib/mise.ps1 — Capa 2 en Windows: CLIs y lenguajes con mise. Requiere lib\common.ps1.

function Install-MiseTools {
    param([string]$Tier = 'normal')

    if (-not (Test-Command mise)) {
        if ($DevEnv.DryRun) { Write-Log -Level Dry 'mise aún no está instalado (lo instala la capa 1).' }
        else { throw 'mise no está instalado: revisa la capa 1 (packages\winget.json).' }
    }

    # 1. Config global: ~/.config/mise/config.toml (+ conf.d/full.toml con -Full)
    $cfgDir = Join-Path $HOME '.config\mise'
    Install-ConfigFile (Join-Path $DevEnv.Root 'mise.toml') (Join-Path $cfgDir 'config.toml')
    if ($Tier -eq 'full') {
        Install-ConfigFile (Join-Path $DevEnv.Root 'mise.full.toml') (Join-Path $cfgDir 'conf.d\full.toml')
    }

    # 2. Shims en el PATH: hacen que rg, fd, node... funcionen también en shells
    #    no interactivas (Claude Code, VS Code, tareas), donde no corre `mise activate`.
    Add-UserPath (Join-Path $env:LOCALAPPDATA 'mise\shims')

    # 3. Instalar lo que falta y actualizar lo demás (respeta versiones fijadas en mise.toml).
    $env:MISE_YES = '1'   # sólo para esta ejecución: no preguntar al instalar la config global
    try {
        Invoke-Native mise @('install')
        Invoke-Native mise @('upgrade')
        Invoke-Native mise @('reshim')
    } finally { Remove-Item Env:MISE_YES -ErrorAction SilentlyContinue }
}
