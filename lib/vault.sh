# lib/vault.sh — Vault de Obsidian en Linux/macOS. Requiere lib/common.sh.
#
# La ruta y la URL salen de las respuestas de `chezmoi init` (claves vault y vault_repo):
#   - el vault ya es un repo git  -> git pull (si tiene remoto)
#   - no existe y hay URL         -> git clone (si el remoto está vacío, se siembra con la plantilla)
#   - no existe y no hay URL      -> se crea desde vault-template/ como repo git nuevo
#   - existe pero no es repo git  -> no se toca

# read_vault_config: define VAULT_DIR y VAULT_REPO.
read_vault_config() {
  local data=""
  VAULT_DIR=; VAULT_REPO=
  if has chezmoi && has jq; then data="$(chezmoi data --format json 2>/dev/null || true)"; fi
  if [ -n "$data" ]; then   # con if: un `[ ] &&` fallido dentro de $( ) corta el script por set -e
    VAULT_DIR="$(printf '%s' "$data" | jq -r '.vault // empty')"
    VAULT_REPO="$(printf '%s' "$data" | jq -r '.vault_repo // empty')"
  fi
  VAULT_DIR="${VAULT_DIR:-${OBSIDIAN_VAULT:-$HOME/obsidian-vault}}"
}

# seed_vault: copia la plantilla al vault y hace el primer commit.
seed_vault() {
  run mkdir -p "$VAULT_DIR"
  run cp -R "$DEV_ENV_ROOT/vault-template/." "$VAULT_DIR/"
  [ -d "$VAULT_DIR/.git" ] || run git -C "$VAULT_DIR" init -b main
  run git -C "$VAULT_DIR" add -A
  run git -C "$VAULT_DIR" commit -m "Vault inicial (plantilla de dev-env)"
}

sync_vault() {
  read_vault_config
  info "Vault: $VAULT_DIR${VAULT_REPO:+  |  remoto: $VAULT_REPO}"

  if [ -d "$VAULT_DIR/.git" ]; then
    if [ -z "$(git -C "$VAULT_DIR" remote)" ]; then
      if [ -n "$VAULT_REPO" ]; then
        run git -C "$VAULT_DIR" remote add origin "$VAULT_REPO"
        info "Remoto añadido. Para subir el vault: git -C \"$VAULT_DIR\" push -u origin main"
      else
        info "El vault no tiene remoto: nada que actualizar."
      fi
    elif ! run git -C "$VAULT_DIR" pull --ff-only --autostash; then
      warn "No se pudo actualizar el vault (¿cambios divergentes?). Resuélvelo a mano con git en $VAULT_DIR."
    fi
  elif [ -d "$VAULT_DIR" ] && [ -n "$(ls -A "$VAULT_DIR" 2>/dev/null)" ]; then
    warn "$VAULT_DIR existe pero no es un repo git: no lo toco. Para sincronizarlo: git init y añade un remoto."
  elif [ -n "$VAULT_REPO" ]; then
    run git clone "$VAULT_REPO" "$VAULT_DIR" || die "No se pudo clonar $VAULT_REPO (¿acceso? prueba: gh auth login)."
    if [ "$DRY_RUN" = 0 ] && ! git -C "$VAULT_DIR" rev-parse -q --verify HEAD >/dev/null; then
      info "El remoto está vacío: se siembra con la plantilla."
      seed_vault
      info "Para subirlo: git -C \"$VAULT_DIR\" push -u origin main"
    fi
  else
    plan "Crear vault nuevo desde la plantilla en $VAULT_DIR"
    seed_vault
  fi
}
