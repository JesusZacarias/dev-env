# lib/dotfiles.sh — Capa 3 en Linux/macOS: dotfiles con chezmoi. Requiere lib/common.sh.

# add_line_to_file <archivo> <línea>: añade la línea si no está (con respaldo previo).
add_line_to_file() {
  local file="$1" line="$2"
  if [ -f "$file" ] && grep -qF -- "$line" "$file"; then info "Ya enlazado: $file"; return 0; fi
  backup_file "$file"
  if [ "$DRY_RUN" = 1 ]; then dry "añadir a $file: $line"; return 0; fi
  info "> añadir a $file: $line"
  printf '\n# dev-env\n%s\n' "$line" >> "$file"
}

install_dotfiles() {
  export PATH="$HOME/.local/bin:$PATH"   # chezmoi en Linux se instala aquí
  if ! has chezmoi; then
    [ "$DRY_RUN" = 1 ] && { dry "chezmoi aún no está instalado (lo instala la capa 1)."; } || die "chezmoi no está instalado: revisa la capa 1."
  fi

  # Valores por defecto para las preguntas de `chezmoi init` (tu nombre/email actuales de git).
  # Si ya vienen definidas (p. ej. desde un instalador), se respetan.
  DEV_ENV_GIT_NAME="${DEV_ENV_GIT_NAME:-$(git config --global user.name 2>/dev/null || true)}"
  DEV_ENV_GIT_EMAIL="${DEV_ENV_GIT_EMAIL:-$(git config --global user.email 2>/dev/null || true)}"
  export DEV_ENV_GIT_NAME DEV_ENV_GIT_EMAIL

  local cfg="${XDG_CONFIG_HOME:-$HOME/.config}/chezmoi/chezmoi.toml" yes_flag=""
  [ "${ACCEPT_DEFAULTS:-0}" = 1 ] && yes_flag="--promptDefaults"

  if [ "$DRY_RUN" = 1 ]; then
    if [ ! -f "$cfg" ] || ! has chezmoi; then
      dry "chezmoi init --source $DEV_ENV_ROOT $yes_flag  (preguntará nombre, email y ruta del vault)"
      dry "respaldar archivos que cambien y chezmoi apply"
    else
      info "Cambios que aplicaría chezmoi (chezmoi diff):"
      chezmoi diff --no-pager 2>&1 | sed 's/^/    /' || true
    fi
  else
    # init sin capturar la salida, para que las preguntas se vean.
    info "> chezmoi init --source $DEV_ENV_ROOT $yes_flag"
    # shellcheck disable=SC2086
    chezmoi init --source "$DEV_ENV_ROOT" $yes_flag
    # Respaldar cada archivo existente que chezmoi va a modificar (R = script, se omite).
    chezmoi status 2>/dev/null | while IFS= read -r l; do
      [ "${l:1:1}" = R ] && continue
      backup_file "$HOME/${l:3}"
    done
    run chezmoi apply --force
  fi

  # Enlazar los archivos de shell gestionados (no sobrescribimos tu .bashrc/.profile).
  local rc='[ -f "$HOME/.config/dev-env/shellrc.sh" ] && . "$HOME/.config/dev-env/shellrc.sh"'
  local pf='[ -f "$HOME/.config/dev-env/profile.sh" ] && . "$HOME/.config/dev-env/profile.sh"'
  add_line_to_file "$HOME/.bashrc"  "$rc"
  add_line_to_file "$HOME/.profile" "$pf"
  if [ "$OS" = macos ]; then   # zsh es el shell por defecto en macOS
    add_line_to_file "$HOME/.zshrc"    "$rc"
    add_line_to_file "$HOME/.zprofile" "$pf"
  fi
}
