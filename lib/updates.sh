# lib/updates.sh — Buscar, instalar y deshacer actualizaciones en Linux/macOS. Requiere lib/common.sh y lib/mise.sh.
# Equivale a lib/updates.ps1. Sólo mira lo que gestiona dev-env: las herramientas de mise.toml y, en macOS, el Brewfile.

MISE_PREV="$DEV_ENV_HOME/mise-previous"   # before.toml / after.toml de la última actualización

# mise_tool_names: nombres de la sección [tools] de mise.toml.
mise_tool_names() {
  sed -n '/^\[tools\]/,/^\[[^t]/p' "$DEV_ENV_ROOT/mise.toml" | sed -n 's/^"\{0,1\}\([^"#[:space:]=]*\)"\{0,1\}[[:space:]]*=.*/\1/p'
}

# in_list <elemento> <lista separada por comas>: lista vacía = todos.
in_list() {
  [ -z "$2" ] && return 0
  case ",$2," in *",$1,"*) return 0 ;; *) return 1 ;; esac
}

# find_mise_updates: imprime "mise <nombre> <actual> <nueva>" por línea. Devuelve 1 si no se pudo comprobar.
find_mise_updates() {
  local json errs names name cur new
  has mise || { warn "mise no está instalado: ejecuta ./bootstrap.sh" >&2; return 1; }
  has jq || { warn "Falta jq (lo instala la capa 2): ejecuta ./bootstrap.sh" >&2; return 1; }
  errs="$(mktemp)"
  if ! json="$(cd "$DEV_ENV_ROOT" && MISE_TRUSTED_CONFIG_PATHS="$DEV_ENV_ROOT" mise outdated --bump --json 2>"$errs")"; then
    warn "mise no pudo buscar versiones: $(tail -1 "$errs")" >&2; rm -f "$errs"; return 1
  fi
  names=",$(mise_tool_names | tr '\n' ',')"
  [ -n "$json" ] && printf '%s' "$json" | jq -r '.[] | select(.bump != null) | [.name, (.current // "-"), .bump] | @tsv' |
    while read -r name cur new; do
      case "$names" in *",$name,"*) printf 'mise %s %s %s\n' "$name" "$cur" "$new" ;; esac
    done
  # Sin red, mise sólo avisa y sale con 0: no hay que confundirlo con "todo al día".
  if grep -q 'Remote versions cannot be fetched' "$errs"; then
    warn "mise no pudo consultar algunas herramientas (¿red o límite de GitHub?)." >&2; rm -f "$errs"; return 1
  fi
  rm -f "$errs"
}

# find_brew_updates: imprime "brew|cask <nombre> <actual> <nueva>". Las apps que se actualizan solas no salen.
# TODO: verificar en macOS.
find_brew_updates() {
  local kind flag out wanted line name cur new
  has brew || { warn "Homebrew no está instalado: ejecuta ./bootstrap.sh" >&2; return 1; }
  brew update --quiet >/dev/null 2>&1 || { warn "Homebrew no pudo actualizar su lista." >&2; return 1; }
  for kind in brew cask; do
    flag=--formula; [ "$kind" = cask ] && flag=--cask
    out="$(brew outdated "$flag" --verbose 2>/dev/null)" || { warn "brew outdated $flag falló." >&2; return 1; }
    wanted=",$(sed -n "s/^ *$kind \"\([^\"]*\)\".*/\1/p" "$DEV_ENV_ROOT/packages/Brewfile" | tr '\n' ',')"
    # Formato: "gh (2.1.0) < 2.2.0"  ·  "wezterm (1.0) != 1.1"
    printf '%s\n' "$out" | while read -r line; do
      name="${line%% *}"
      case "$wanted" in *",$name,"*) ;; *) continue ;; esac
      cur="${line#*(}"; cur="${cur%%)*}"; new="${line##* }"
      printf '%s %s %s %s\n' "$kind" "$name" "${cur// /}" "$new"
    done
  done
}

# find_updates: todo lo anterior. Devuelve 1 si algo no se pudo comprobar.
find_updates() {
  local rc=0
  if ! curl -sSI --max-time 8 https://github.com >/dev/null 2>&1; then warn "Sin conexión a Internet." >&2; return 1; fi
  find_mise_updates || rc=1
  if [ "$OS" = macos ]; then find_brew_updates || rc=1; fi
  return "$rc"
}

# show_updates: lista las actualizaciones; no cambia nada.
show_updates() {
  local list rc=0 kind name cur new
  step "Buscar actualizaciones"
  list="$(find_updates)" || rc=1
  if [ -n "$list" ]; then
    printf '%s\n' "$list" | while read -r kind name cur new; do info "$name  $cur -> $new  ($kind)"; done
    info "Instalar todo: ./bootstrap.sh upgrade   ·   sólo algunas: ./bootstrap.sh upgrade --only nombre1,nombre2"
  elif [ "$rc" = 0 ]; then ok "Todo está al día."; fi
  [ "$OS" = macos ] || info "Los paquetes de apt/dnf/flatpak se actualizan con ./bootstrap.sh update"
  [ "$rc" = 0 ] || warn "La búsqueda está incompleta (avisos de arriba)."
  return "$rc"
}

# install_updates <nombres separados por comas | vacío = todo>
install_updates() {
  local only="$1" list kind name cur new before failed="" names="," rc=0
  step "[1/3] CLIs y lenguajes (mise)"
  list="$(find_updates)" || { rc=1; warn "La búsqueda está incompleta: se instala lo que se ha encontrado."; }
  [ -n "$list" ] || [ "$rc" = 0 ] || { err "No se pudo buscar actualizaciones."; return 1; }
  for name in $(printf '%s\n' "$list" | awk '{print $2}'); do names="$names$name,"; done
  for name in $(printf '%s' "$only" | tr ',' ' '); do
    case "$names" in *",$name,"*) ;; *) warn "$name: sin actualización pendiente." ;; esac
  done

  # El bucle lee de un here-doc (no de una tubería) para conservar $failed; </dev/null: que nadie consuma la lista.
  local toml="$DEV_ENV_ROOT/mise.toml" started=0
  while read -r kind name cur new; do
    [ "$kind" = mise ] || continue
    in_list "$name" "$only" || continue
    if [ "$started" = 0 ]; then
      started=1
      backup_file "$toml"
      run mkdir -p "$MISE_PREV"
      run cp "$toml" "$MISE_PREV/before.toml"
      run cp "$toml" "$MISE_PREV/after.toml"
    fi
    info "$name: $cur -> $new"
    before="$(cksum < "$toml")"
    if (cd "$DEV_ENV_ROOT" && run env MISE_YES=1 MISE_TRUSTED_CONFIG_PATHS="$DEV_ENV_ROOT" mise upgrade --bump --pin "$name") </dev/null &&
       { [ "$DRY_RUN" = 1 ] || [ "$before" != "$(cksum < "$toml")" ]; }; then
      [ "$DRY_RUN" = 1 ] || ok "$name actualizado."
    else err "$name: mise no pudo actualizarlo."; failed="$failed $name"; fi
    run cp "$toml" "$MISE_PREV/after.toml"
  done <<EOF
$list
EOF
  if [ "$started" = 1 ]; then
    install_config_file "$toml" "${XDG_CONFIG_HOME:-$HOME/.config}/mise/config.toml"
    run mise reshim
  else info "Nada que actualizar."; fi

  step "[2/3] Apps"
  started=0
  while read -r kind name cur new; do
    case "$kind" in brew) kind=--formula ;; cask) kind=--cask ;; *) continue ;; esac
    in_list "$name" "$only" || continue
    started=1
    info "$name: $cur -> $new"
    if run brew upgrade "$kind" "$name" </dev/null; then [ "$DRY_RUN" = 1 ] || ok "$name actualizado."
    else err "$name: Homebrew no pudo actualizarlo."; failed="$failed $name"; fi
  done <<EOF
$list
EOF
  [ "$started" = 1 ] || info "Nada que actualizar."

  step "[3/3] Diagnóstico (doctor)"
  if [ "$DRY_RUN" = 1 ]; then dry "$DEV_ENV_ROOT/doctor.sh"
  else bash "$DEV_ENV_ROOT/doctor.sh" || warn "El diagnóstico encontró errores (revisa arriba)."; fi

  if [ "$DRY_RUN" = 0 ] && [ -n "$(git -C "$DEV_ENV_ROOT" status --porcelain mise.toml 2>/dev/null)" ]; then
    info "mise.toml ha cambiado: haz commit y push para que tus otros equipos reciban estas versiones."
    info "Si algo de mise no funciona: ./bootstrap.sh restore"
  fi
  [ -z "$failed" ] || { err "No se actualizaron:$failed"; return 1; }
}

# restore_updates: vuelve a las versiones de mise anteriores a la última actualización.
restore_updates() {
  local toml="$DEV_ENV_ROOT/mise.toml" before="$MISE_PREV/before.toml"
  step "[1/2] Volver a las versiones anteriores (mise)"
  [ -f "$before" ] || die "No hay versiones anteriores guardadas."
  if cmp -s "$before" "$toml"; then ok "mise.toml ya tiene las versiones anteriores."
  else
    # Si mise.toml cambió después (git pull, edición a mano), restaurarlo entero perdería esos cambios.
    cmp -s "$MISE_PREV/after.toml" "$toml" || die "mise.toml ha cambiado desde la última actualización. Compáralo a mano con $before"
    backup_file "$toml"
    run cp "$before" "$toml" || die "No se pudo restaurar mise.toml."
  fi
  install_config_file "$toml" "${XDG_CONFIG_HOME:-$HOME/.config}/mise/config.toml"
  (cd "$DEV_ENV_ROOT" && run env MISE_YES=1 MISE_TRUSTED_CONFIG_PATHS="$DEV_ENV_ROOT" mise install) || { err "mise no pudo instalar las versiones anteriores."; return 1; }
  run mise reshim
  step "[2/2] Diagnóstico (doctor)"
  if [ "$DRY_RUN" = 1 ]; then dry "$DEV_ENV_ROOT/doctor.sh"
  else bash "$DEV_ENV_ROOT/doctor.sh" || warn "El diagnóstico encontró errores (revisa arriba)."; fi
}
