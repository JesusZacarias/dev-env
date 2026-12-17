# dev-env

Mi entorno de desarrollo con IA, reproducible en **Windows, Debian/Ubuntu, Fedora y macOS** con un solo comando.

| Capa | Herramienta | Qué hace |
|---|---|---|
| 1. Paquetes | winget / brew / apt / dnf / flatpak | Apps gráficas ([Herdr](https://herdr.dev), WezTerm, Obsidian, VS Code) y dependencias base |
| 2. CLIs y lenguajes | [mise](https://mise.jdx.dev) | rg, fd, fzf, bat, eza, node, python… iguales en todos los SO |
| 3. Configuración | [chezmoi](https://chezmoi.io) | Dotfiles con plantillas por SO |
| 4. IA | Claude Code | `~/.claude/` (CLAUDE.md, settings, skills) |

## Instalación

### Windows: instalador gráfico (lo más fácil)
Descarga [`Instalar.bat`](https://github.com/JesusZacarias/dev-env/raw/main/Instalar.bat) y ábrelo con doble clic.
El repo es privado: inicia sesión en GitHub en el navegador antes de descargarlo (si no, el enlace da 404).
Cuando el `.bat` clone el repo, Git abrirá el navegador para iniciar sesión.
Si no encuentra el repo, instala Git y lo clona en `%USERPROFILE%\dev-env`. Después abre una ventana donde:
- rellenas tus datos (git, vault) y eliges el perfil;
- **Simular** muestra lo que haría, sin cambiar nada; **Instalar** lo aplica;
- ves el avance de cada paso y el log en vivo;
- al final, el diagnóstico te dice qué falló y cómo arreglarlo, con un botón para pedir ayuda a Claude.

Si ya clonaste el repo, haz doble clic en `Instalar.bat` dentro de la carpeta.

### Windows: desde la terminal
```powershell
# 1. Git (si no lo tienes)
winget install --id Git.Git -e
# 2. Clonar
git clone https://github.com/JesusZacarias/dev-env.git $HOME\dev-env; cd $HOME\dev-env
# 3. Ejecutar (instala PowerShell 7 si hace falta y se relanza)
powershell -ExecutionPolicy Bypass -File .\bootstrap.ps1
```

### Debian / Ubuntu / Fedora
```bash
sudo apt install -y git   # o: sudo dnf install -y git
git clone https://github.com/JesusZacarias/dev-env.git ~/dev-env && cd ~/dev-env
./bootstrap.sh
```

### macOS
```bash
xcode-select --install    # trae git
git clone https://github.com/JesusZacarias/dev-env.git ~/dev-env && cd ~/dev-env
./bootstrap.sh
```

## Opciones

| Windows | Linux/macOS | Efecto |
|---|---|---|
| `-DryRun` | `--dry-run` | Sólo muestra lo que haría |
| `-Minimal` | `--minimal` | Sólo el núcleo |
| `-Full` | `--full` | Núcleo + opcionales (Ollama, Podman…) |
| `-SkipGui` | `--skip-gui` | Sin apps gráficas |
| `-Mode update` | `update` | Repite la instalación forzando actualizaciones (no sube las versiones fijas de mise) |
| `-Mode check` | `check` | Busca actualizaciones, sin instalar nada |
| `-Mode upgrade [-Only a,b]` | `upgrade [--only a,b]` | Instala las versiones nuevas: todas o las elegidas |
| `-Mode restore` | `restore` | Vuelve a las versiones de mise anteriores a la última actualización |

Logs en `~/.dev-env/logs/`, respaldos de configs en `~/.dev-env/backups/<fecha>/`.

Después de la instalación, `doctor` (`.\doctor.ps1` / `./doctor.sh`) verifica el estado, y el bootstrap muestra el checklist de pasos manuales.

## Si algo falla
1. Lee el log (la ruta sale al principio y al final) y ejecuta `doctor`.
2. Abre Claude Code en la carpeta del repo y escribe `/diagnosticar`: lee el log, encuentra la causa y propone el arreglo.
   Si el fallo fue antes de instalar Claude Code, instálalo aparte: `irm https://claude.ai/install.ps1 | iex` (Windows) o `curl -fsSL https://claude.ai/install.sh | bash`.

Más detalle en [docs/MANUAL.md](docs/MANUAL.md).
