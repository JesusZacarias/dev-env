# lib/claude.sh — Capa 4 en Linux/macOS: Claude Code y sincronización ai/ -> ~/.claude/.
# Requiere lib/common.sh y lib/mise.sh (install_config_file).
#
# Qué se sincroniza:
#   ai/CLAUDE.md      -> ~/.claude/CLAUDE.md      (se reemplaza, con respaldo si cambia)
#   ai/settings.json  -> ~/.claude/settings.json  (se FUSIONA: lo del repo gana, lo local se conserva)
#   ai/skills/<x>/    -> ~/.claude/skills/<x>/    (archivo a archivo; tus otras skills no se tocan)
#   ai/templates/     -> ~/.claude/templates/

CLAUDE_HOME="$HOME/.claude"

# Fusión recursiva de JSON: objetos se mezclan, listas se unen sin duplicar, el resto gana el repo.
JQ_MERGE='def m($a; $b):
  if ($a|type) == "object" and ($b|type) == "object" then
    reduce ($b|keys_unsorted[]) as $k ($a; .[$k] = m(.[$k]; $b[$k]))
  elif ($a|type) == "array" and ($b|type) == "array" then $a + ($b - $a)
  else $b end;
m(.[0]; .[1])'

install_claude_code() {
  export PATH="$HOME/.local/bin:$PATH"   # el instalador nativo deja aquí el binario
  if ! has claude; then
    if [ "$DRY_RUN" = 1 ]; then dry "curl -fsSL https://claude.ai/install.sh | bash"; return 0; fi
    info "> curl -fsSL https://claude.ai/install.sh | bash"
    curl -fsSL https://claude.ai/install.sh | bash 2>&1 | tee -a "${LOG_FILE:-/dev/null}" | sed 's/^/    /'
    [ "${PIPESTATUS[0]}" = 0 ] && [ "${PIPESTATUS[1]}" = 0 ] || die "Falló el instalador de Claude Code."
    has claude || die "Claude Code se instaló pero 'claude' no está en el PATH (~/.local/bin)."
    ok "Claude Code instalado: $(claude --version 2>/dev/null)"
  elif [ "$MODE" = update ]; then
    run claude update
  else
    ok "Claude Code presente: $(claude --version 2>/dev/null) (se actualiza solo)."
  fi
}

merge_claude_settings() {
  local src="$DEV_ENV_ROOT/ai/settings.json" dest="$CLAUDE_HOME/settings.json" tmp
  [ -f "$src" ] || return 0
  if [ ! -f "$dest" ]; then install_config_file "$src" "$dest"; return 0; fi
  if ! has jq; then
    [ "$DRY_RUN" = 1 ] && { dry "fusionar $src en $dest (jq lo instala la capa 2)"; return 0; }
    die "jq no está disponible: revisa la capa 2 (mise)."
  fi
  tmp="$(mktemp)"
  jq -s "$JQ_MERGE" "$dest" "$src" > "$tmp" || { rm -f "$tmp"; die "No se pudo fusionar $dest (¿JSON inválido?)."; }
  if [ "$(jq -S . "$tmp")" = "$(jq -S . "$dest")" ]; then
    info "Sin cambios: $dest"
  else
    backup_file "$dest"
    if [ "$DRY_RUN" = 1 ]; then dry "fusionar $src en $dest"; else info "> fusionar $src en $dest"; cp "$tmp" "$dest"; fi
  fi
  rm -f "$tmp"
}

# sync_dir <origen> <destino>: copia cada archivo (menos .gitkeep) con respaldo si cambia.
sync_dir() {
  local src="$1" dest="$2" f
  [ -d "$src" ] || return 0
  find "$src" -type f ! -name .gitkeep | while IFS= read -r f; do
    install_config_file "$f" "$dest/${f#"$src"/}"
  done
}

sync_claude_config() {
  [ -f "$DEV_ENV_ROOT/ai/CLAUDE.md" ] && install_config_file "$DEV_ENV_ROOT/ai/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md"
  merge_claude_settings
  sync_dir "$DEV_ENV_ROOT/ai/skills"    "$CLAUDE_HOME/skills"
  sync_dir "$DEV_ENV_ROOT/ai/templates" "$CLAUDE_HOME/templates"
}
