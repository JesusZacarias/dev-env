# lib/common.sh — Funciones comunes para bootstrap.sh y doctor.sh (Linux/macOS).
# Compatible con bash 3.2 (el de macOS): nada de arrays asociativos ni ${var,,}.
# Uso: . "$DEV_ENV_ROOT/lib/common.sh"

DEV_ENV_ROOT="${DEV_ENV_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DEV_ENV_HOME="$HOME/.dev-env"           # logs y respaldos
STAMP="$(date +%Y%m%d-%H%M%S)"          # marca única de esta ejecución
DRY_RUN=0
LOG_FILE=""

# ---------- Colores (sólo si la salida es una terminal) ----------
if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_GRAY=$'\033[90m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_RED=$'\033[31m'; C_CYAN=$'\033[36m'; C_DCYAN=$'\033[2;36m'
else
  C_RESET=; C_GRAY=; C_GREEN=; C_YELLOW=; C_RED=; C_CYAN=; C_DCYAN=
fi

# ---------- Log ----------
log_init() {  # log_init <nombre>
  mkdir -p "$DEV_ENV_HOME/logs"
  LOG_FILE="$DEV_ENV_HOME/logs/${1:-bootstrap}-$STAMP.log"
  info "Log: $LOG_FILE"
}

_log() {  # _log <NIVEL> <prefijo> <color> <mensaje...>
  local level="$1" prefix="$2" color="$3"; shift 3
  printf '%s%s %s%s\n' "$color" "$prefix" "$*" "$C_RESET"
  [ -n "$LOG_FILE" ] && printf '%s [%s] %s\n' "$(date +%H:%M:%S)" "$level" "$*" >> "$LOG_FILE"
  return 0
}
info() { _log INFO  '   '       "$C_GRAY"   "$@"; }
ok()   { _log OK    ' ✔ '       "$C_GREEN"  "$@"; }
warn() { _log WARN  ' ! '       "$C_YELLOW" "$@"; }
err()  { _log ERROR ' ✖ '       "$C_RED"    "$@" >&2; }
step() { _log STEP  '==>'       "$C_CYAN"   "$@"; }
dry()  { _log DRY   '[dry-run]' "$C_DCYAN"  "$@"; }
die()  { err "$@"; exit 1; }

# ---------- Ejecución (respeta --dry-run) ----------

# run <comando...>: ejecuta un comando y guarda su salida en el log; en dry-run sólo lo muestra.
run() {
  if [ "$DRY_RUN" = 1 ]; then dry "$*"; return 0; fi
  info "> $*"
  "$@" 2>&1 | tee -a "${LOG_FILE:-/dev/null}" | sed 's/^/    /'
  return "${PIPESTATUS[0]}"
}

# sudo_run <comando...>: como run, pero con sudo si no somos root.
# plan <texto>: describe una acción de alto nivel (en dry-run con prefijo [dry-run]).
plan() { if [ "$DRY_RUN" = 1 ]; then dry "$*"; else info "$*"; fi; }

sudo_run() {
  if [ "$(id -u)" -eq 0 ]; then run "$@"; else run sudo "$@"; fi
}

# ---------- Utilidades ----------
has() { command -v "$1" >/dev/null 2>&1; }

# detect_os: define OS (debian|fedora|macos), DISTRO (ID real), ARCH (x64|arm64).
detect_os() {
  ARCH="$(uname -m)"
  case "$ARCH" in x86_64|amd64) ARCH=x64 ;; aarch64|arm64) ARCH=arm64 ;; esac

  # DEV_ENV_FORCE_OS permite simular otro SO en --dry-run (pruebas).
  if [ -n "${DEV_ENV_FORCE_OS:-}" ]; then OS="$DEV_ENV_FORCE_OS"; DISTRO="$OS (forzado)"; return 0; fi

  case "$(uname -s)" in
    Darwin) OS=macos; DISTRO="macOS $(sw_vers -productVersion 2>/dev/null)" ;;
    Linux)
      [ -r /etc/os-release ] || die "No se encontró /etc/os-release; distro no soportada."
      # shellcheck disable=SC1091
      . /etc/os-release
      DISTRO="${PRETTY_NAME:-$ID}"
      case " ${ID:-} ${ID_LIKE:-} " in
        *" debian "*|*" ubuntu "*) OS=debian ;;
        *" fedora "*)              OS=fedora ;;
        *) die "Distro no soportada: $DISTRO (soportadas: Debian/Ubuntu, Fedora)." ;;
      esac ;;
    MINGW*|MSYS*|CYGWIN*) die "Estás en Windows: usa bootstrap.ps1." ;;
    *) die "SO no soportado: $(uname -s)" ;;
  esac
}

# backup_file <ruta>: copia a ~/.dev-env/backups/<stamp>/ conservando la ruta relativa a $HOME.
backup_file() {
  local src="$1" rel dest
  [ -e "$src" ] || return 0
  case "$src" in "$HOME"/*) rel="${src#"$HOME"/}" ;; *) rel="${src#/}" ;; esac
  dest="$DEV_ENV_HOME/backups/$STAMP/$rel"
  run mkdir -p "$(dirname "$dest")"
  run cp -a "$src" "$dest"
}
