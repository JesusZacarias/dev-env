# lib/mise.sh — Capa 2 en Linux/macOS: CLIs y lenguajes con mise. Requiere lib/common.sh.

# install_config_file <origen> <destino>: copia con respaldo si el destino existe y es distinto.
install_config_file() {
  local src="$1" dest="$2"
  if [ -f "$dest" ] && cmp -s "$src" "$dest"; then info "Sin cambios: $dest"; return 0; fi
  backup_file "$dest"
  run mkdir -p "$(dirname "$dest")"
  run cp "$src" "$dest"
}

install_mise_tools() {
  if ! has mise; then
    [ "$DRY_RUN" = 1 ] && dry "mise aún no está instalado (lo instala la capa 1)." || die "mise no está instalado: revisa la capa 1."
  fi
  local cfg="${XDG_CONFIG_HOME:-$HOME/.config}/mise"
  install_config_file "$DEV_ENV_ROOT/mise.toml" "$cfg/config.toml"
  [ "$PROFILE" = full ] && install_config_file "$DEV_ENV_ROOT/mise.full.toml" "$cfg/conf.d/full.toml"

  # Shims para shells no interactivas: se añaden al PATH en ~/.profile (capa 3, chezmoi).
  # Aquí sólo los exportamos para el resto de esta ejecución.
  export PATH="${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims:$PATH"

  run env MISE_YES=1 mise install
  run env MISE_YES=1 mise upgrade
  run mise reshim
}
