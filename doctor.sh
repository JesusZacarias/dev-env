#!/usr/bin/env bash
# doctor.sh — Verifica el estado del entorno (Linux/macOS). Sólo lee: no cambia nada.
#   ./doctor.sh            diagnóstico completo
#   ./doctor.sh --offline  sin consultas de red (no hace git fetch del vault)
# Sale con código 1 si hay algún error (✖); los avisos (!) no cuentan como error.
set -uo pipefail

DEV_ENV_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DEV_ENV_ROOT/lib/common.sh"

OFFLINE=0
case "${1:-}" in --offline) OFFLINE=1 ;; -h|--help) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac

N_OK=0; N_WARN=0; N_FAIL=0
pass() { ok "$@";   N_OK=$((N_OK + 1)); }
note() { warn "$@"; N_WARN=$((N_WARN + 1)); }
fail() { err "$@";  N_FAIL=$((N_FAIL + 1)); }

# Mismo PATH que una shell nueva: binarios de ~/.local/bin y shims de mise.
export PATH="$HOME/.local/bin:${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims:$PATH"

# need <comando> <nombre> [fail|warn]: comprueba que existe y muestra la primera línea de --version.
need() {
  local cmd="$1" name="$2" level="${3:-fail}" ver
  if has "$cmd"; then
    ver="$("$cmd" --version 2>/dev/null | head -n1 | sed 's/, commit .*$//')"
    pass "$name${ver:+: $ver}"
  elif [ "$level" = warn ]; then note "$name: no encontrado ($cmd)"
  else fail "$name: no encontrado ($cmd)"; fi
}

detect_os

step "Capa 1: paquetes base"
need git git
need gh "GitHub CLI"
need mise mise
need chezmoi chezmoi
if [ -d "$HOME/Applications/Herdr.app" ] || [ -d /Applications/Herdr.app ] || [ -e "$HOME/.local/bin/herdr-app" ]; then pass "Herdr instalado"
else note "Herdr no está instalado (normal con --skip-gui): curl -fsSL https://releases.herdr.dev/app/install.sh | sh"; fi
if has gh; then
  gh auth status >/dev/null 2>&1 && pass "GitHub CLI con sesión iniciada" || note "GitHub CLI sin sesión: ejecuta gh auth login"
fi

step "Capa 2: mise (CLIs y lenguajes)"
if has mise; then
  missing="$(cd "$HOME" && mise ls --missing 2>/dev/null)"
  if [ -z "$missing" ]; then pass "Todas las herramientas de mise están instaladas"
  else fail "Faltan herramientas de mise (arregla con: mise install):"; printf '%s\n' "$missing" | sed 's/^/      /'; fi
  before="$N_FAIL"
  for t in rg fd fzf zoxide eza bat lazygit delta jq glow starship node python uv; do
    has "$t" || fail "$t no está en el PATH (¿shims de mise? revisa ~/.profile)"
  done
  [ "$N_FAIL" = "$before" ] && pass "CLIs en el PATH (rg, fd, fzf, bat, node, python, uv…)"
fi

step "Capa 3: chezmoi (dotfiles)"
if has chezmoi; then
  if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/chezmoi/chezmoi.toml" ]; then
    pending="$(chezmoi status 2>/dev/null | grep -v '^.R' || true)"
    if [ -z "$pending" ]; then pass "Dotfiles al día (chezmoi status vacío)"
    else note "Dotfiles con diferencias (revisa: chezmoi diff; aplica: chezmoi apply):"; printf '%s\n' "$pending" | sed 's/^/      /'; fi
  else
    fail "chezmoi sin configurar: ejecuta el bootstrap"
  fi
fi
grep -qF '.config/dev-env/shellrc.sh' "$HOME/.bashrc" 2>/dev/null && pass "~/.bashrc carga shellrc.sh" || note "~/.bashrc no carga ~/.config/dev-env/shellrc.sh"
if [ "$OS" = macos ]; then
  grep -qF '.config/dev-env/shellrc.sh' "$HOME/.zshrc" 2>/dev/null && pass "~/.zshrc carga shellrc.sh" || note "~/.zshrc no carga ~/.config/dev-env/shellrc.sh"
fi

step "Capa 4: Claude Code"
need claude "Claude Code"
if has claude; then
  auth="$(claude auth status 2>/dev/null || true)"
  if printf '%s' "$auth" | grep -q '"loggedIn": *true'; then pass "Claude Code con sesión iniciada"
  else note "Claude Code sin sesión: ejecuta claude"; fi
fi
if [ -f "$HOME/.claude/CLAUDE.md" ] && cmp -s "$DEV_ENV_ROOT/ai/CLAUDE.md" "$HOME/.claude/CLAUDE.md"; then
  pass "~/.claude/CLAUDE.md igual al del repo"
else note "~/.claude/CLAUDE.md distinto del repo o ausente (se sincroniza con el bootstrap)"; fi
if [ -f "$HOME/.claude/settings.json" ]; then
  if ! has jq; then note "jq no disponible: no se valida settings.json"
  elif jq -e . "$HOME/.claude/settings.json" >/dev/null 2>&1; then pass "~/.claude/settings.json es JSON válido"
  else fail "~/.claude/settings.json no es JSON válido"; fi
else note "~/.claude/settings.json no existe"; fi

step "Vault de Obsidian"
VAULT_DIR=""
has chezmoi && has jq && VAULT_DIR="$(chezmoi data --format json 2>/dev/null | jq -r '.vault // empty')"
VAULT_DIR="${VAULT_DIR:-${OBSIDIAN_VAULT:-$HOME/obsidian-vault}}"
if [ ! -d "$VAULT_DIR" ]; then
  fail "No existe el vault: $VAULT_DIR"
elif [ ! -d "$VAULT_DIR/.git" ]; then
  note "El vault no es un repo git (no se sincroniza): $VAULT_DIR"
else
  pass "Vault: $VAULT_DIR"
  if [ -z "$(git -C "$VAULT_DIR" remote)" ]; then note "El vault no tiene remoto"
  else
    [ "$OFFLINE" = 0 ] && { GIT_TERMINAL_PROMPT=0 git -C "$VAULT_DIR" fetch -q 2>/dev/null || note "No se pudo consultar el remoto del vault (¿red/acceso?)"; }
    ab="$(git -C "$VAULT_DIR" rev-list --left-right --count '@{u}...HEAD' 2>/dev/null || true)"
    if [ -z "$ab" ]; then note "La rama del vault no sigue a ninguna remota (git push -u origin main)"
    else
      set -- $ab   # detrás delante
      if [ "$1" = 0 ] && [ "$2" = 0 ]; then pass "Vault sincronizado con el remoto"
      else note "Vault: $1 commit(s) por bajar, $2 por subir"; fi
    fi
  fi
  [ -z "$(git -C "$VAULT_DIR" status --porcelain)" ] || note "El vault tiene cambios sin commit"
fi

step "Resumen"
msg="$N_OK correctos, $N_WARN avisos, $N_FAIL errores"
if [ "$N_FAIL" -gt 0 ]; then err "$msg"; exit 1; elif [ "$N_WARN" -gt 0 ]; then warn "$msg"; else ok "$msg"; fi
