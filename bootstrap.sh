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
#   ./bootstrap.sh check         busca actualizaciones, sin instalar nada
#   ./bootstrap.sh upgrade       las instala (todas, o sólo --only uv,gh)
#   ./bootstrap.sh restore       vuelve a las versiones de mise anteriores a la última actualización
#   ./bootstrap.sh --yes         sin preguntas: usa valores por defecto
set -euo pipefail

DEV_ENV_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DEV_ENV_ROOT/lib/common.sh"
. "$DEV_ENV_ROOT/lib/packages.sh"
. "$DEV_ENV_ROOT/lib/mise.sh"
. "$DEV_ENV_ROOT/lib/dotfiles.sh"
. "$DEV_ENV_ROOT/lib/claude.sh"
. "$DEV_ENV_ROOT/lib/vault.sh"
. "$DEV_ENV_ROOT/lib/updates.sh"

MODE=install; MINIMAL=0; FULL=0; SKIP_GUI=0; ACCEPT_DEFAULTS=0; ONLY=

usage() { sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    install|update|check|upgrade|restore) MODE="$1" ;;
    --dry-run)  DRY_RUN=1 ;;
    --minimal)  MINIMAL=1 ;;
    --full)     FULL=1 ;;
    --skip-gui) SKIP_GUI=1 ;;
    -y|--yes)   ACCEPT_DEFAULTS=1 ;;  # sin preguntas: valores por defecto
    --only)     shift; ONLY="${1:-}" ;;  # con upgrade: nombres separados por comas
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
    macos)  install_brew ;;
    debian|fedora)
      ok "$([ "$OS" = debian ] && echo apt || echo dnf) disponible (flatpak se instala en la capa 1)."
      if [ "$(id -u)" -ne 0 ] && [ "$DRY_RUN" = 0 ]; then
        has sudo || die "Se necesita sudo para instalar paquetes del sistema."
        sudo -v || die "No se pudo obtener sudo."   # pide la contraseña una vez al principio
      fi ;;
  esac
  return 0
}

step_system_packages() {
  header 3 "Capa 1: paquetes del sistema ($OS)"
  install_layer1
}

step_mise()   { header 4 "Capa 2: mise (CLIs y lenguajes)"; install_mise_tools; }
step_dotfiles() { header 5 "Capa 3: chezmoi (dotfiles)"; install_dotfiles; }
step_claude() { header 6 "Capa 4: Claude Code (CLAUDE.md, settings.json, skills)"; install_claude_code; sync_claude_config; }
step_vault()  { header 7 "Vault de Obsidian"; sync_vault; }

step_doctor() {
  header 8 "Diagnóstico (doctor)"
  [ "$DRY_RUN" = 1 ] && { dry "$DEV_ENV_ROOT/doctor.sh"; return 0; }
  bash "$DEV_ENV_ROOT/doctor.sh" || warn "El diagnóstico encontró errores (revisa arriba)."
}

manual_checklist() {
  step "Pasos manuales pendientes"
  info "[ ] gh auth login"
  info "[ ] claude   (iniciar sesión, si no lo has hecho)"
  info "[ ] Abrir el vault en Obsidian (carpeta \$OBSIDIAN_VAULT)"
  info "[ ] Obsidian -> Ajustes -> General -> Command line interface: activar"
  info "[ ] Obsidian -> Complementos comunitarios: desactivar modo restringido e instalar \"Git\" (Vinzent), Tasks, Kanban, Calendar"
  info "[ ] Herdr: abrirlo desde tus aplicaciones y ejecutar claude dentro"
}

# ---------- Ejecución ----------
trap 'err "Falló en la línea $LINENO. Revisa el log: $LOG_FILE"' ERR

case "$MODE" in
  check|upgrade|restore)
    detect_os
    # Los shims de mise (jq, etc.) pueden no estar en el PATH de esta shell.
    export PATH="$HOME/.local/bin:${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims:$PATH"
    rc=0
    case "$MODE" in
      check)   show_updates || rc=1 ;;
      upgrade) install_updates "$ONLY" || rc=1 ;;
      restore) restore_updates || rc=1 ;;
    esac
    [ "$rc" = 0 ] && ok "Terminado$([ "$DRY_RUN" = 1 ] && echo ' (dry-run, no se cambió nada)'). Log: $LOG_FILE"
    exit "$rc" ;;
esac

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
