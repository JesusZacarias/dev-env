#!/usr/bin/env bash
# bootstrap.sh — Script maestro del entorno de desarrollo (Debian/Ubuntu, Fedora, macOS).
# Idempotente: instala lo que falta y actualiza lo demás.
#
#   ./bootstrap.sh --dry-run     sólo muestra qué haría
#   ./bootstrap.sh               instalación normal
#   ./bootstrap.sh --minimal     sólo el núcleo
#   ./bootstrap.sh --full        núcleo + opcionales
#   ./bootstrap.sh --skip-gui    sin apps gráficas
#   ./bootstrap.sh update        actualiza todo lo instalado
set -euo pipefail

DEV_ENV_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DEV_ENV_ROOT/lib/common.sh"

MODE=install; MINIMAL=0; FULL=0; SKIP_GUI=0

usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    install|update) MODE="$1" ;;
    --dry-run)  DRY_RUN=1 ;;
    --minimal)  MINIMAL=1 ;;
    --full)     FULL=1 ;;
    --skip-gui) SKIP_GUI=1 ;;
    --os)       shift; export DEV_ENV_FORCE_OS="${1:-}" ;;  # sólo para probar dry-run de otro SO
    -h|--help)  usage 0 ;;
    *) err "Opción desconocida: $1"; usage 1 ;;
  esac
  shift
done

[ -n "${DEV_ENV_FORCE_OS:-}" ] && [ "$DRY_RUN" = 0 ] && die "--os sólo se permite junto con --dry-run."
[ "$MINIMAL" = 1 ] && [ "$FULL" = 1 ] && die "--minimal y --full son incompatibles."
PROFILE=normal; [ "$MINIMAL" = 1 ] && PROFILE=minimal; [ "$FULL" = 1 ] && PROFILE=full

log_init "bootstrap-$MODE"
TOTAL=8
header()  { step "[$1/$TOTAL] $2"; }
pending() { warn "Aún no implementado ($1)."; }

# ---------- Pasos ----------

step_detect() {
  header 1 "Detectar sistema"
  detect_os
  info "SO: $DISTRO ($OS), arquitectura: $ARCH"
  info "bash: $BASH_VERSION  |  Modo: $MODE  |  Perfil: $PROFILE  |  GUI: $([ "$SKIP_GUI" = 1 ] && echo no || echo sí)"
  info "Repo: $DEV_ENV_ROOT"
  [ "$(id -u)" -eq 0 ] && warn "Ejecutando como root: no es necesario; se usará sudo sólo cuando haga falta."
  return 0
}

step_package_manager() {
  header 2 "Gestor de paquetes"
  case "$OS" in
    macos)  if has brew; then ok "Homebrew disponible."; else plan "instalar Homebrew"; pending "Fase 3"; fi ;;
    debian) ok "apt (Debian/Ubuntu)"; [ "$SKIP_GUI" = 0 ] && { plan "asegurar flatpak + Flathub"; pending "Fase 3"; } ;;
    fedora) ok "dnf (Fedora)";        [ "$SKIP_GUI" = 0 ] && { plan "asegurar flatpak + Flathub"; pending "Fase 3"; } ;;
  esac
  return 0
}

step_system_packages() {
  header 3 "Capa 1: paquetes del sistema ($OS)"
  plan "añadir repos de terceros e instalar packages/ (perfil=$PROFILE, gui=$([ "$SKIP_GUI" = 1 ] && echo no || echo sí))"
  pending "Fase 3"
}

step_mise()   { header 4 "Capa 2: mise (CLIs y lenguajes)"; plan "mise install (según mise.toml)"; pending "Fase 4"; }
step_dotfiles() { header 5 "Capa 3: chezmoi (dotfiles)"; plan "respaldar configs y chezmoi init --apply --source $DEV_ENV_ROOT"; pending "Fase 5"; }
step_claude() { header 6 "Capa 4: Claude Code (CLAUDE.md, settings.json, skills)"; plan "instalar/actualizar Claude Code y sincronizar ai/ -> ~/.claude/"; pending "Fase 6"; }
step_vault()  { header 7 "Vault de Obsidian"; plan "clonar o actualizar el vault en \$OBSIDIAN_VAULT"; pending "Fase 7"; }

step_doctor() {
  header 8 "Diagnóstico (doctor)"
  if [ -x "$DEV_ENV_ROOT/doctor.sh" ]; then "$DEV_ENV_ROOT/doctor.sh"; else pending "Fase 8"; fi
}

manual_checklist() {
  step "Pasos manuales pendientes"
  info "[ ] gh auth login"
  info "[ ] claude   (iniciar sesión, si no lo has hecho)"
  info "[ ] Abrir el vault en Obsidian (carpeta \$OBSIDIAN_VAULT)"
  info "[ ] Obsidian -> Ajustes -> General -> Command line interface: activar"
  info "[ ] Instalar plugins: Obsidian Git, Tasks, Kanban, Calendar"
  info "[ ] Warp/WezTerm: elegir la fuente \"JetBrainsMono Nerd Font\""
}

# ---------- Ejecución ----------
trap 'err "Falló en la línea $LINENO. Revisa el log: $LOG_FILE"' ERR

step_detect
step_package_manager
step_system_packages
step_mise
step_dotfiles
step_claude
step_vault
step_doctor
manual_checklist
ok "Terminado$([ "$DRY_RUN" = 1 ] && echo ' (dry-run, no se cambió nada)'). Log: $LOG_FILE"
