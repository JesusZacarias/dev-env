# dev-env

Mi entorno de desarrollo con IA, reproducible en **Windows, Debian/Ubuntu, Fedora y macOS** con un solo comando.

| Capa | Herramienta | Qué hace |
|---|---|---|
| 1. Paquetes | winget / brew / apt / dnf / flatpak | Apps gráficas y dependencias base |
| 2. CLIs y lenguajes | [mise](https://mise.jdx.dev) | rg, fd, fzf, bat, eza, node, python… iguales en todos los SO |
| 3. Configuración | [chezmoi](https://chezmoi.io) | Dotfiles con plantillas por SO |
| 4. IA | Claude Code | `~/.claude/` (CLAUDE.md, settings, skills) |

## Instalación en 3 pasos

### Windows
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
| `-Full` | `--full` | Núcleo + opcionales (Ollama, Docker/Podman, Espanso, Zed…) |
| `-SkipGui` | `--skip-gui` | Sin apps gráficas |
| `-Mode update` | `update` | Actualiza todo lo instalado |

Logs en `~/.dev-env/logs/`, respaldos de configs en `~/.dev-env/backups/<fecha>/`.

Después de la instalación, `doctor` verifica el estado y el bootstrap muestra el checklist de pasos manuales.
Más detalle en [docs/MANUAL.md](docs/MANUAL.md).
