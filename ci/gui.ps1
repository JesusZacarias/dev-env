# ci/gui.ps1 — Abre el instalador gráfico con Windows PowerShell 5.1 en modo autoprueba (simulación) y comprueba que termina.
param([string]$Shots = (Join-Path ([IO.Path]::GetTempPath()) 'dev-env-gui'), [int]$TimeoutSec = 120)
$ErrorActionPreference = 'Stop'
$gui = Join-Path (Split-Path -Parent $PSScriptRoot) 'installer\DevEnvInstaller.ps1'
New-Item -ItemType Directory -Force $Shots | Out-Null
foreach ($n in 'config.png', 'progress.png', 'result.png', 'error.txt') { Remove-Item (Join-Path $Shots $n) -ErrorAction SilentlyContinue }

$env:DEV_ENV_GUI_SHOT = $Shots; $env:DEV_ENV_GUI_ACTION = 'simulate'
$p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$gui`"" -PassThru
if (-not $p.WaitForExit($TimeoutSec * 1000)) { $p.Kill(); throw "El instalador no terminó en $TimeoutSec s." }
$err = Join-Path $Shots 'error.txt'
if (Test-Path $err) { throw (Get-Content $err -Raw) }
foreach ($n in 'config.png', 'progress.png', 'result.png') { if (-not (Test-Path (Join-Path $Shots $n))) { throw "Falta la captura $n." } }
Write-Host "✔ Instalador gráfico: simulación completa. Capturas en $Shots"
