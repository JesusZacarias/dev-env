# dev-env — contexto para Claude

Bootstrap reproducible del entorno de desarrollo en Windows, Debian/Ubuntu, Fedora y macOS.
Manual completo: `docs/MANUAL.md` (léelo antes de cambios grandes).

## Arquitectura
- `bootstrap.ps1` (Windows) y `bootstrap.sh` (Linux/macOS): 8 pasos. Capa 1 paquetes, capa 2 mise,
  capa 3 chezmoi, capa 4 Claude Code, vault de Obsidian y doctor.
- La lógica de cada capa está en `lib/<capa>.sh` y `lib/<capa>.ps1`. Las dos versiones deben comportarse igual:
  si cambias una, cambia la otra.
- `doctor.sh` y `doctor.ps1` sólo leen: diagnostican cada capa.
- `Instalar.bat` abre `installer/DevEnvInstaller.ps1`, un instalador gráfico WPF sólo para Windows, compatible con PowerShell 5.1.
  Ejecuta `bootstrap.ps1 -Yes` (las respuestas de chezmoi llegan por las variables `DEV_ENV_GIT_NAME`, `DEV_ENV_GIT_EMAIL`,
  `DEV_ENV_VAULT` y `DEV_ENV_VAULT_REPO`) y `doctor.ps1 -Json`. Para saber en qué paso va, lee la salida: las líneas
  `==> [n/8]`, `✖` y `!`. Si cambias ese formato, revisa el instalador.
- Actualizaciones: `lib/updates.*` (modos `check`, `upgrade` y `restore` del bootstrap). El instalador lee `-Mode check -Json`
  y los pasos `==> [n/3]` de `upgrade`. Las versiones de `mise.toml` son fijas: sólo las cambia `upgrade`.
- Revisar la interfaz sin hacer clic: `DEV_ENV_GUI_SHOT=<carpeta>` y `DEV_ENV_GUI_ACTION=doctor|simulate|check|upgrade`
  (`upgrade` sólo simula) guardan capturas `config.png`, `updates.png`, `progress.png` y `result.png` y cierran la ventana;
  si algo falla, dejan `error.txt`. Lánzalo con `powershell.exe -STA -File installer\DevEnvInstaller.ps1`.
- En `doctor.ps1`, cada comprobación con aviso o error lleva una recomendación (`fix`), que el instalador muestra.

## Diagnóstico de fallos
- Logs: `~/.dev-env/logs/bootstrap-<modo>-<fecha>.log` (el más reciente es el último por fecha).
- Respaldos de archivos modificados: `~/.dev-env/backups/<fecha>/`.
- Estado: `./doctor.sh` o `.\doctor.ps1` (`--offline` / `-Offline` sin red).
- Simulación: `./bootstrap.sh --dry-run [--os debian|fedora|macos]`, `.\bootstrap.ps1 -DryRun`.
- Para un fallo, usa la skill `/diagnosticar`.

## CI
- `.github/workflows/ci.yml`: en cada push a `main`, en cada PR y los lunes. Linux: shellcheck, PSScriptAnalyzer, versiones de `mise.toml`
  disponibles y simulación de Debian/Fedora. Windows: simulación y `ci/gui.ps1`. macOS: simulación con bash 3.2 y Brewfile.
- Antes de subir cambios: `mise x shellcheck@0.12.0 -- bash ci/lint.sh`, `ci\lint.ps1` y `ci\gui.ps1`.
- El repo es privado y los minutos de Windows y macOS cuestan más: lo que se pueda comprobar en Linux, va en ese job.

## Reglas al modificar
- bash compatible con 3.2 (macOS): sin arrays asociativos ni `${var,,}`. `.sh` con LF.
- `.ps1` en UTF-8 con BOM y CRLF (si no, Windows PowerShell 5.1 rompe las tildes). `bootstrap.ps1` debe
  arrancar en 5.1 hasta relanzarse con pwsh 7.
- Toda acción con efectos pasa por `run`/`plan`/`sudo_run` (bash) o `Invoke-Step`/`Invoke-Native` (PowerShell),
  para respetar el dry-run.
- Antes de sobrescribir un archivo del usuario: `backup_file` / `Backup-Item`.
- Idempotencia: ejecutar dos veces seguidas no debe cambiar nada la segunda vez.
- Cuando verifiques algo marcado `TODO: verificar en <SO>` en `packages/` o `lib/`, quita el TODO en el mismo cambio.
- No ejecutes el bootstrap real sin pedir permiso: instala software y modifica archivos del usuario.
  `--dry-run` y doctor sí se pueden ejecutar libremente.
- Commits en español, con un título corto en imperativo.
