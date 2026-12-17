# Manual de dev-env

Guía completa: qué hace el bootstrap, cómo usarlo día a día, cómo personalizarlo y qué hacer si algo falla.
Para instalar por primera vez basta con el [README](../README.md).

- [1. Cómo está organizado](#1-cómo-está-organizado)
- [2. Primera instalación](#2-primera-instalación) ([procedimiento recomendado](#21-procedimiento-recomendado-menos-errores-más-rápido) · [instalador gráfico](#22-instalador-gráfico-windows) · [si ya tienes cosas instaladas](#23-si-la-máquina-ya-tiene-cosas-instaladas))
- [3. Qué hace cada paso](#3-qué-hace-cada-paso)
- [4. Uso diario](#4-uso-diario)
- [5. Personalizar](#5-personalizar)
- [6. Qué toca en tu máquina y cómo deshacerlo](#6-qué-toca-en-tu-máquina-y-cómo-deshacerlo)
- [7. Vault de Obsidian](#7-vault-de-obsidian)
- [8. Solución de problemas](#8-solución-de-problemas)
- [9. Estructura del repo](#9-estructura-del-repo)

---

## 1. Cómo está organizado

El entorno se monta en 4 capas, siempre en el mismo orden. Cada una depende de la anterior:

| Capa | Herramienta | Qué instala o configura | Se define en |
|---|---|---|---|
| 1. Paquetes | winget / apt / dnf / flatpak / brew | git, gh, mise, chezmoi, fuente, Herdr, WezTerm, Obsidian, VS Code | `packages/` |
| 2. CLIs y lenguajes | mise | rg, fd, fzf, bat, eza, lazygit, node, python, uv… (mismas versiones en todos los SO) | `mise.toml`, `mise.full.toml` |
| 3. Configuración | chezmoi | `.gitconfig`, perfil de shell, starship, WezTerm, variable `OBSIDIAN_VAULT` | `dotfiles/` |
| 4. IA | Claude Code | `~/.claude/CLAUDE.md`, `settings.json`, skills | `ai/` |

Además, el bootstrap prepara el **vault de Obsidian** (`vault-template/`) y al final ejecuta **doctor**, que revisa que todo quedó bien.

Principios:
- **Idempotente:** se puede ejecutar las veces que quieras. Instala lo que falta, actualiza lo demás y no duplica nada.
- **Respaldo antes de tocar:** cualquier archivo tuyo que se vaya a modificar se copia antes a `~/.dev-env/backups/<fecha>/`.
- **Todo queda en un log:** `~/.dev-env/logs/bootstrap-<modo>-<fecha>.log`.
- **Simulación:** con `-DryRun` / `--dry-run` muestra lo que haría sin cambiar nada.

## 2. Primera instalación

Los 3 comandos por SO están en el [README](../README.md#instalación). Lo que conviene saber antes:

**Te hará estas preguntas** (sólo la primera vez; las guarda chezmoi):

| Pregunta | Valor por defecto | Para qué |
|---|---|---|
| Tu nombre (para git) | el de `git config user.name` | `.gitconfig` |
| Tu email (para git) | el de `git config user.email` | `.gitconfig` |
| Ruta del vault de Obsidian | `~/obsidian-vault` | `OBSIDIAN_VAULT` y paso 7 |
| URL git del vault | vacío | Si la das, clona tus notas; si no, crea un vault nuevo |

Con `-Yes` / `--yes` no pregunta y usa los valores por defecto.
**En una máquina nueva no uses `-Yes`**, o el vault se creará vacío en vez de clonar tus notas.

**Durante la instalación:**
- **Windows:** si arrancas con Windows PowerShell 5.1, instala PowerShell 7 y se relanza solo. winget puede pedir permiso de administrador (UAC) para algunas apps. No ejecutes el script como administrador.
- **Linux:** pide la contraseña de `sudo` una vez al principio.
- **macOS:** instala Homebrew si no está (pide la contraseña).

**Al terminar** muestra los pasos manuales: `gh auth login`, iniciar sesión en `claude`, abrir el vault en Obsidian e instalar sus plugins, y abrir Herdr.
Después **abre una terminal nueva**, para que se carguen el PATH y el perfil.

### 2.1 Procedimiento recomendado (menos errores, más rápido)

Ten a mano antes de empezar:
- Tu nombre y email de git.
- La URL del repo de notas: `https://github.com/<usuario>/<repo-notas>.git`.
- Tu cuenta de GitHub y la de Claude (para iniciar sesión).
- Conexión estable: la primera instalación descarga varios GB (apps, node, python).

**Paso a paso:**

1. **Actualiza el sistema primero** (Windows Update, `sudo apt upgrade`, `sudo dnf upgrade`, actualizaciones de macOS).
   Evita reinicios a mitad de la instalación y fallos de dependencias.
2. **Instala git y clona el repo** (comandos del README).
3. **Opcional, recomendado: instala Claude Code antes que nada** e inicia sesión. Así, si algo falla, ya lo tienes para diagnosticar.
   El bootstrap verá que está instalado y no lo repetirá.
   ```powershell
   irm https://claude.ai/install.ps1 | iex; claude      # Windows (abre una terminal nueva si 'claude' no aparece)
   ```
   ```bash
   curl -fsSL https://claude.ai/install.sh | bash && claude   # Linux/macOS
   ```
4. **Inicia sesión en GitHub antes del bootstrap** si `gh` ya está instalado (si no, hazlo justo al terminar).
   Sin credenciales, no se puede clonar el vault privado.
5. **Simula primero:** `-DryRun` / `--dry-run`. Es obligatorio en Linux y macOS, que aún no se han probado en una máquina real:
   revisa que los paquetes y repos que lista tengan sentido para tu sistema.
6. **Ejecuta el bootstrap tú mismo, en una terminal normal y sin `-Yes`**, para contestar las preguntas de chezmoi
   (sobre todo la URL del vault). No lo lances desde Claude Code: Claude no puede contestar esas preguntas,
   ni las ventanas de UAC, ni la contraseña de `sudo`.
7. **No lo ejecutes como administrador / root.** Pedirá permisos cuando los necesite.
8. **Quédate cerca** los primeros minutos: winget puede abrir ventanas de UAC y Linux puede pedir `sudo` otra vez si tarda mucho.
9. **Si falla, no empieces de cero:** lee el error, corrige y vuelve a ejecutar. Lo ya instalado no se repite.
   Para que Claude lo diagnostique: abre `claude` en la carpeta del repo y escribe `/diagnosticar` (ver [8](#8-solución-de-problemas)).
10. **Al terminar:** abre una terminal nueva, ejecuta `doctor` y completa el checklist de pasos manuales.
11. **En Obsidian:** abre el vault, desactiva el modo restringido, instala el plugin **"Git"** (de Vinzent) y configúralo ([7](#7-vault-de-obsidian)).
12. **Si arreglaste algo del repo durante la instalación**, haz commit y push. Así la siguiente máquina ya no tendrá ese error.

**Linux y macOS (primera vez):** antes de una máquina real, puedes probar en una VM o en WSL con Ubuntu (`wsl --install -d Ubuntu`),
usando `--skip-gui` si no hay escritorio. Lo que falle ahí se arregla en el repo antes de ir a la máquina real.

### 2.2 Instalador gráfico (Windows)

`Instalar.bat` (doble clic) abre una ventana que usa por debajo el mismo `bootstrap.ps1` y el mismo `doctor.ps1`.
Funciona con el Windows PowerShell 5.1 que trae Windows, así que sirve en una máquina recién formateada.

- **Repo privado:** para descargar `Instalar.bat` suelto, inicia sesión en GitHub en el navegador
  (repo → `Instalar.bat` → *Download raw file*). Al clonar, Git abre el navegador para iniciar sesión (Git Credential Manager).
- **Descargado suelto:** si no está dentro del repo, instala Git con winget, clona el repo en `%USERPROFILE%\dev-env`
  (o hace `git pull` si ya estaba) y abre la ventana.
- **Pantalla 1, Configura tu entorno:**
  - Nombre, email, carpeta y URL del vault, perfil, y "sin apps gráficas".
  - Las respuestas se pasan a chezmoi, así que no hay preguntas en la terminal.
  - Si la máquina ya tiene configuración guardada, se muestra bloqueada y se conserva.
  - **Simular** = `-DryRun`. **Instalar** pide confirmación. **Sólo diagnosticar** ejecuta el doctor.
  - **Buscar actualizaciones** muestra qué hay nuevo para que elijas qué instalar ([4.1](#41-actualizar)).
- **Pantalla 2, Progreso:**
  - Cada paso en la barra lateral: ○ pendiente, ◐ en curso, ✔ bien, ! con avisos, ✖ falló, – no se llegó a ejecutar.
  - Barra de avance, último mensaje, tiempo transcurrido y log en vivo.
  - **Cancelar** detiene el proceso y sus hijos; lo ya instalado se conserva.
- **Pantalla 3, Resultado:**
  - Un aviso de color: verde (todo bien), amarillo (avisos), rojo (errores o la instalación se detuvo, indicando en qué paso).
  - **Necesita atención:** cada problema con "Cómo arreglarlo" y un botón **Copiar**. Debajo, el detalle por capa.
  - Botones: volver a diagnosticar, abrir el log, abrir el manual y **Pedir ayuda a Claude**, que abre una terminal en el repo
    con `claude '/diagnosticar'` (si Claude Code aún no está instalado, ofrece instalarlo).
  - Tras instalar, la lista de pasos manuales para ir marcando.

Limitaciones:
- Las ventanas de UAC de winget siguen apareciendo: acéptalas.
- Si un repo privado pide credenciales, se abre la ventana de inicio de sesión de Git. Si no, el clonado falla en lugar
  de quedarse esperando; en ese caso ejecuta `gh auth login` y vuelve a pulsar Instalar.
- Linux y macOS todavía no tienen versión gráfica: usa `bootstrap.sh` (sección 2.1).

### 2.3 Si la máquina ya tiene cosas instaladas

El bootstrap no reinstala lo que ya existe: lo detecta, lo actualiza y lo respeta.

| Ya tienes | Qué pasa |
|---|---|
| Git, VS Code, Obsidian, etc. | winget los detecta y sólo busca actualización. Si alguno se instaló de forma que winget no reconoce, intentará instalarlo (normalmente el instalador actualiza encima) |
| Claude Code | Si `claude` ya funciona, no se toca; la sesión iniciada se conserva |
| `~/.claude/CLAUDE.md` | Se **reemplaza** por el del repo (con respaldo) |
| `~/.claude/settings.json` | Se **fusiona**: conservas tus claves y se añaden las del repo |
| `~/.gitconfig` | Se **reemplaza** por la plantilla (con respaldo). Tus alias o ajustes propios pásalos después a `~/.gitconfig.local`, que se sigue cargando |
| `~/.wezterm.lua`, `~/.config/starship.toml` | Se reemplazan (con respaldo) |
| Perfil de PowerShell, `~/.bashrc`, `~/.profile` | No se reemplazan: sólo se añade una línea bajo `# dev-env` |
| Node o Python instalados por otra vía | No se desinstalan. En la terminal interactiva mandan las versiones de mise; en programas que no cargan el perfil (VS Code, Claude Code) en Windows puede usarse la instalación anterior, porque el PATH del sistema va antes que el del usuario. Si molesta, desinstala la anterior |
| Una carpeta de vault existente | Si es repo git, hace pull; si no, no se toca (sólo avisa) |

Todo lo reemplazado queda en `~/.dev-env/backups/<fecha>/` ([cómo restaurar](#6-qué-toca-en-tu-máquina-y-cómo-deshacerlo)).
**Antes de Instalar, pulsa Simular:** el log dice, programa por programa, "instalado, buscando actualización" o "no instalado",
y qué archivos respaldaría.

## 3. Qué hace cada paso

| Paso | Qué hace |
|---|---|
| 1. Detectar sistema | SO, distro, arquitectura, versión del shell |
| 2. Gestor de paquetes | Windows: comprueba winget. macOS: instala Homebrew. Linux: pide sudo |
| 3. Capa 1 | Instala o actualiza los paquetes del manifiesto de tu SO, según el perfil (`core`, `extra`, `full`) y `--skip-gui`. En Linux añade antes los repos de terceros (`packages/repos/`) |
| 4. Capa 2 | Copia `mise.toml` a `~/.config/mise/config.toml` (y `mise.full.toml` a `conf.d/full.toml` con `-Full`), pone los *shims* de mise en el PATH y ejecuta `mise install` + `mise upgrade` |
| 5. Capa 3 | `chezmoi init` (preguntas), respalda lo que va a cambiar y `chezmoi apply`. Enlaza tu perfil de shell con el gestionado (añade una línea, no reemplaza tu archivo). En Windows instala el módulo PSFzf |
| 6. Capa 4 | Instala Claude Code si falta (instalador oficial) y sincroniza `ai/` con `~/.claude/` (detalle en [5.4](#54-claude-code-ai)) |
| 7. Vault | Clona, crea o actualiza el vault (detalle en [7](#7-vault-de-obsidian)) |
| 8. Doctor | Diagnóstico final (detalle en [4.2](#42-doctor)) |

### Perfiles

| Opción | Qué instala |
|---|---|
| `-Minimal` / `--minimal` | Sólo el grupo `core` |
| (ninguna) | `core` + `extra` |
| `-Full` / `--full` | `core` + `extra` + `full` (Ollama, Podman, herramientas de `mise.full.toml`) |
| `-SkipGui` / `--skip-gui` | Combinable con cualquiera: omite las apps gráficas (útil en servidores o WSL) |

## 4. Uso diario

### 4.1 Actualizar

En Windows, abre `Instalar.bat` y pulsa **Buscar actualizaciones**. Marca lo que quieras y pulsa **Actualizar**.
Desde una terminal:

| Windows | Linux/macOS | Qué hace |
|---|---|---|
| `.\bootstrap.ps1 -Mode check` | `./bootstrap.sh check` | Muestra qué hay nuevo, sin instalar nada |
| `.\bootstrap.ps1 -Mode upgrade` | `./bootstrap.sh upgrade` | Instala todo lo nuevo. Sólo algunas: `-Only uv,GitHub.cli` / `--only uv,gh` |
| `.\bootstrap.ps1 -Mode restore` | `./bootstrap.sh restore` | Vuelve a las versiones de mise anteriores a la última actualización |

- Sólo se mira lo que gestiona dev-env: las herramientas de `mise.toml` y las apps de `winget.json` (Windows) o del `Brewfile` (macOS).
  El resto de programas de tu equipo no se toca. En Linux, los paquetes del sistema se actualizan con `update`.
- Claude Code, Herdr y, en macOS, las apps con actualización propia (VS Code, Obsidian) no aparecen: se actualizan solas.
- `upgrade` respalda `mise.toml`, escribe en él las versiones nuevas y pasa el doctor.
  **Haz commit y push de `mise.toml`** para que tus otros equipos las reciban; mientras no lo hagas, un `git pull` que traiga
  otro `mise.toml` dará conflicto.
- **Volver atrás** sólo afecta a mise, porque las apps no siempre permiten instalar una versión anterior. Deshace la última
  actualización y, si `mise.toml` ha cambiado después, se detiene para no perder esos cambios.
- mise ignora las versiones publicadas hace menos de 24 horas.

Para repetir la instalación completa forzando actualizaciones:
```powershell
.\bootstrap.ps1 -Mode update      # Windows
```
```bash
./bootstrap.sh update             # Linux/macOS
```

Antes conviene traer los últimos cambios del repo con `git pull`.
`update` hace lo mismo que la instalación, pero además fuerza las actualizaciones: `claude update`, `chezmoi upgrade`, PSFzf, etc.
Las CLIs y lenguajes de mise no suben de versión con `update`: para eso está `upgrade`.

### 4.2 Doctor

```powershell
.\doctor.ps1              # Windows
.\doctor.ps1 -Offline     # sin red (no consulta el remoto del vault)
```
```bash
./doctor.sh               # Linux/macOS
./doctor.sh --offline
```

Revisa sin cambiar nada:
- **Capa 1:** git, gh, mise y chezmoi con sus versiones; Herdr; sesión de `gh`.
- **Capa 2:** que no falte ninguna herramienta de mise y que estén en el PATH.
- **Capa 3:** que los dotfiles estén al día (`chezmoi status`) y que el perfil de shell los cargue.
- **Capa 4:** Claude Code instalado y con sesión; `CLAUDE.md` igual al del repo; `settings.json` válido.
- **Vault:** que exista, sea repo git, tenga remoto, esté sincronizado y sin cambios pendientes.

Cada línea sale como ✔ (bien), ! (aviso) o ✖ (error). Termina con código 1 sólo si hay errores.

### 4.3 Simular

`-DryRun` / `--dry-run` muestra cada comando con el prefijo `[dry-run]` sin ejecutarlo. Úsalo antes de aplicar cambios que hayas hecho al repo.
En Linux/macOS, `--os debian|fedora|macos` (sólo junto con `--dry-run`) simula otro SO.

## 5. Personalizar

Regla general: **cambia el repo, no tu máquina.** Luego vuelve a ejecutar el bootstrap (o sólo la herramienta de esa capa) y haz commit, para que el cambio llegue a tus otras máquinas.

### 5.1 Añadir un paquete (capa 1)

**Windows**, en `packages/winget.json`:
```json
{ "id": "Mozilla.Firefox", "name": "Firefox", "group": "extra", "gui": true }
```
- `group`: `core` (siempre), `extra` (no con `-Minimal`) o `full` (sólo con `-Full`).
- `gui: true` hace que se omita con `-SkipGui`. `"enabled": false` lo desactiva sin borrarlo.
- El ID se busca con `winget search firefox`.

**Debian/Ubuntu** (`packages/apt.txt`) y **Fedora** (`packages/dnf.txt`), una línea por paquete:
```
extra gui firefox      # <grupo> <gui|-> <paquete>
```
Si el paquete necesita un repo de terceros, añádelo en `packages/repos/apt.sh` o `packages/repos/dnf.sh`.

**Flatpak** (`packages/flatpak.txt`): `<grupo> <debian|fedora|all> <app-id>`.

**macOS** (`packages/Brewfile`): `brew "paquete"` o `cask "app"`. Si es gráfico, va dentro del bloque `if gui`.

**Herdr** no está en los manifiestos: se instala con su instalador oficial (`Install-Herdr` en `lib/packages.ps1`,
`install_herdr` en `lib/packages.sh`) y después se actualiza solo. En macOS sólo funciona con Apple Silicon.
Quitar un paquete del manifiesto no lo desinstala de las máquinas que ya lo tienen.

### 5.2 Añadir una CLI o un lenguaje (capa 2)

Desde la raíz del repo, `mise use --pin go` la instala y añade su versión exacta a `mise.toml`.
Para ver qué hay disponible: `mise registry | rg nombre`.

Las versiones de `mise.toml` son fijas: la instalación usa ésas y no la última. Para subirlas o volver atrás, ver [4.1](#41-actualizar).
Las herramientas pesadas u opcionales van en `mise.full.toml`.

### 5.3 Dotfiles (capa 3)

Los archivos viven en `dotfiles/` con la nomenclatura de chezmoi:

| En el repo | En tu máquina |
|---|---|
| `dot_gitconfig.tmpl` | `~/.gitconfig` |
| `dot_wezterm.lua` | `~/.wezterm.lua` |
| `dot_config/starship.toml` | `~/.config/starship.toml` |
| `dot_config/dev-env/shellrc.sh.tmpl` | `~/.config/dev-env/shellrc.sh` (bash/zsh interactivo) |
| `dot_config/dev-env/profile.sh.tmpl` | `~/.config/dev-env/profile.sh` (login: PATH, variables) |
| `dot_config/powershell/profile.ps1.tmpl` | `~/.config/powershell/profile.ps1` (sólo Windows) |

- El prefijo `dot_` se convierte en `.`. La extensión `.tmpl` indica una plantilla con variables (`{{ .name }}`, `{{ .vault }}`, `{{ if eq .chezmoi.os "windows" }}`).
- Para editar: cambia el archivo en `dotfiles/`, revisa con `chezmoi diff` y aplica con `chezmoi apply`.
- Si editaste un archivo directamente en tu máquina, `chezmoi diff` muestra la diferencia. `chezmoi apply` la sobrescribe, así que pasa primero el cambio al repo.
- **Ajustes sólo de una máquina:** `~/.gitconfig` incluye `~/.gitconfig.local`, que no está en el repo. Para la shell, añade líneas a tu `~/.bashrc` / `~/.zshrc` / perfil de pwsh **debajo** de la línea `# dev-env`.
- `dotfiles/.chezmoiignore` decide qué archivos no se instalan en cada SO.

### 5.4 Claude Code (`ai/`)

| En el repo | En tu máquina | Cómo se sincroniza |
|---|---|---|
| `ai/CLAUDE.md` | `~/.claude/CLAUDE.md` | Se reemplaza (con respaldo si cambia) |
| `ai/settings.json` | `~/.claude/settings.json` | **Se fusiona**: si una clave está en los dos, gana el repo; las claves que sólo tienes en local se conservan; las listas (permisos) se unen sin duplicados |
| `ai/skills/<nombre>/` | `~/.claude/skills/<nombre>/` | Archivo a archivo; las skills que no estén en el repo no se tocan |
| `ai/templates/` | `~/.claude/templates/` | Archivo a archivo |

- Una skill es una carpeta con un `SKILL.md` (frontmatter `name` y `description`, y las instrucciones). Ponla en `ai/skills/<nombre>/SKILL.md`.
- Skills incluidas: `/cargar-contexto` y `/guardar-decision` ([7.1](#71-notas-de-proyecto-y-claude)).
- La fusión no borra claves. Si quitas un permiso de `ai/settings.json`, quítalo también a mano de `~/.claude/settings.json`.

### 5.5 Plantilla del vault

`vault-template/` es lo que recibe un vault **nuevo** (o un remoto vacío). Cambiarla no afecta a vaults que ya existen.

## 6. Qué toca en tu máquina y cómo deshacerlo

| Ruta | Qué es |
|---|---|
| `~/.dev-env/logs/` | Un log por ejecución |
| `~/.dev-env/backups/<fecha>/` | Copias de cada archivo antes de modificarlo, con la misma ruta relativa a `~` |
| `~/.config/mise/` | Config global de mise |
| `~/.config/chezmoi/chezmoi.toml` | Tus respuestas a las preguntas (nombre, email, vault, URL) |
| Archivos de [5.3](#53-dotfiles-capa-3) | Gestionados por chezmoi |
| `~/.bashrc`, `~/.profile` (+ `~/.zshrc`, `~/.zprofile` en macOS) | Sólo se les añade una línea bajo `# dev-env` |
| `Documentos\PowerShell\profile.ps1` | Ídem (Windows) |
| PATH de usuario (Windows) | Se añaden `%LOCALAPPDATA%\mise\shims` y `~\.local\bin` |
| `~/.claude/` | [5.4](#54-claude-code-ai) |

**Restaurar un archivo:** copia su versión desde `~/.dev-env/backups/<fecha>/` a su ruta original. Ejemplo:
```powershell
Copy-Item ~\.dev-env\backups\20261215-233851\.gitconfig ~\.gitconfig
```
Si el archivo lo gestiona chezmoi, el siguiente `chezmoi apply` lo volverá a sobrescribir: cambia la plantilla en el repo o quítala de chezmoi.

**Cambiar una respuesta** (por ejemplo, la URL del vault): edita `~/.config/chezmoi/chezmoi.toml` en la sección `[data]` y ejecuta `chezmoi apply`.
También puedes borrar la línea y ejecutar `chezmoi init`, que vuelve a preguntar sólo lo que falta.

## 7. Vault de Obsidian

Lo que hace el paso 7 según el caso:

| Situación | Acción |
|---|---|
| El vault ya es un repo git | `git pull --ff-only --autostash` (si falla, avisa y sigue) |
| Es repo git sin remoto y diste una URL | Añade `origin` y te dice cómo subirlo |
| No existe y hay URL | `git clone`. Si el remoto está vacío, lo llena con la plantilla |
| No existe y no hay URL | Lo crea desde `vault-template/` como repo git nuevo |
| Existe pero no es repo git | No lo toca, sólo avisa |

**Sincronización automática** con el plugin comunitario **"Git"** (autor Vinzent). En el catálogo no se llama "Obsidian Git":
1. *Ajustes → Complementos comunitarios → Desactivar modo restringido → Explorar → "Git"*. Instalar y activar.
2. *Ajustes → Git*:
   - **Auto commit-and-sync interval**: `10` (minutos; 0 = desactivado).
   - **Pull on startup**: activado.
3. Manual: `Ctrl+P` → *Git: Commit-and-sync*.

Si el repo de notas es privado y git pide credenciales, ejecuta antes `gh auth login` (configura git para GitHub).

### 7.1 Notas de proyecto y Claude

Cada proyecto tiene una carpeta en el vault, con una nota principal corta y una nota por decisión:

```
10 Proyectos/
  dev-env/
    dev-env.md                         resumen, estado, forma de trabajo, índice de decisiones
    Decisiones/
      2026-12-16 Usar Herdr.md         contexto, decisión, alternativas, consecuencias
```

- Las notas se enlazan con `[[nombre]]`, así que la vista de grafo de Obsidian muestra cómo se relacionan proyectos y decisiones.
- En Claude Code, `/cargar-contexto` lee sólo la nota principal (o la crea si no existe) y `/guardar-decision` añade una decisión.
- Claude abre las demás notas sólo si la tarea las necesita: por eso conviene que la principal sea corta.
- La nota se asocia al repo por el campo `repo` (URL de `origin`), que es igual en todas las máquinas.
- Plantillas: `Plantillas/Proyecto.md` y `Plantillas/Decision.md`. Un vault que ya existía no las recibe solo: cópialas desde `vault-template/Plantillas/`.

## 8. Solución de problemas

### Primero
1. Mira el **log** de la ejecución: la ruta sale en la primera línea y al final si algo falla.
2. Ejecuta **doctor** para ver el estado de cada capa.
3. Vuelve a ejecutar el bootstrap. Es idempotente, y muchos fallos de red se arreglan con un reintento.

### Problemas conocidos

| Síntoma | Causa y solución |
|---|---|
| `winget no está disponible` | Instala "App Installer" desde Microsoft Store y abre una terminal nueva |
| `No se encontró pwsh 7 tras instalarlo` | Abre una terminal nueva y vuelve a ejecutar `bootstrap.ps1` |
| Comandos como `rg` o `mise` "no encontrado" justo después de instalar | Abre una terminal nueva (el PATH se carga al iniciar) |
| `Response returned status code package: Not Found` al instalar PSFzf | Corregido: se instala desde PSGallery explícitamente. Si vuelve a pasar: `Install-PSResource PSFzf -Repository PSGallery -Scope CurrentUser` |
| `chezmoi: config file template has changed` | Cambió `dotfiles/.chezmoi.toml.tmpl` (por ejemplo, una pregunta nueva). Lo resuelve el bootstrap; a mano: `chezmoi init` |
| El bootstrap se queda esperando sin mostrar nada | Una pregunta de chezmoi esperando respuesta en una terminal sin TTY. Ejecútalo en una terminal normal, o usa `-Yes` / `--yes` |
| `mise WARN newer X release ... ignored by minimum_release_age` | Normal: mise espera 24 h antes de instalar una versión recién publicada |
| No se pudo clonar el vault | Repo privado sin credenciales: `gh auth login` y reintenta |
| Error de sintaxis o caracteres raros en un `.sh` en Linux | Finales de línea CRLF. El `.gitattributes` fuerza LF; si clonaste con otra config: `git rm --cached -r -q . && git reset --hard` (**descarta cambios sin commit** en el repo) |

### Pedir ayuda a Claude Code

El repo incluye `CLAUDE.md` (contexto del proyecto) y la skill `/diagnosticar` en `.claude/skills/`.
Si algo falla:
```bash
cd ~/dev-env
claude
> /diagnosticar
```
Claude lee el último log, ejecuta doctor, localiza la causa, propone el arreglo y lo verifica con `--dry-run` antes de aplicarlo.
Si Claude Code aún no está instalado (el fallo fue antes del paso 6), instálalo aparte:
```powershell
irm https://claude.ai/install.ps1 | iex      # Windows
```
```bash
curl -fsSL https://claude.ai/install.sh | bash   # Linux/macOS
```

## 9. Estructura del repo

```
Instalar.bat                   lanzador del instalador gráfico (Windows)
installer/DevEnvInstaller.ps1  instalador gráfico (WPF)
bootstrap.ps1 / bootstrap.sh   script maestro (8 pasos)
doctor.ps1    / doctor.sh      diagnóstico (sólo lectura)
lib/
  common.*      log, dry-run, respaldos, utilidades
  packages.*    capa 1
  mise.*        capa 2
  dotfiles.*    capa 3
  claude.*      capa 4
  vault.*       vault de Obsidian
  updates.*     buscar, instalar y deshacer actualizaciones
packages/      manifiestos por SO (winget.json, apt.txt, dnf.txt, flatpak.txt, Brewfile, repos/)
mise.toml      CLIs y lenguajes (mise.full.toml: opcionales)
dotfiles/      fuente de chezmoi (.chezmoiroot apunta aquí)
ai/            CLAUDE.md, settings.json, skills/, templates/ -> ~/.claude/
vault-template/ plantilla de vault nuevo
docs/          este manual
ci/            revisiones de scripts y del instalador (las usa GitHub Actions; también se pueden ejecutar a mano)
.github/       CI: revisa y simula en Linux, Windows y macOS en cada push y los lunes
```

Convenciones al modificar scripts:
- **bash:** compatible con bash 3.2 (el de macOS): nada de arrays asociativos ni `${var,,}`. Archivos con LF.
- **PowerShell:** `bootstrap.ps1` arranca en 5.1 y se relanza en 7; el resto puede asumir pwsh 7. Archivos `.ps1` en UTF-8 **con BOM** y CRLF (5.1 lee sin BOM como ANSI y rompe las tildes).
- Toda acción que cambie algo pasa por `run` / `plan` (bash) o `Invoke-Step` / `Invoke-Native` (PowerShell), para que `--dry-run` funcione.
- Antes de sobrescribir un archivo del usuario: `backup_file` / `Backup-Item` (ya lo hacen `install_config_file` / `Install-ConfigFile`).
