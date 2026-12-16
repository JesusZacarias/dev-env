# lib/packages.sh — Capa 1 en Linux/macOS. Requiere lib/common.sh cargado antes.
# Usa las variables del bootstrap: OS, MODE, PROFILE (minimal|normal|full), SKIP_GUI.

PKG_DIR="$DEV_ENV_ROOT/packages"

# ---------- Utilidades ----------

# as_root <cmd...>: sudo si no somos root (sin pasar por run; para tuberías).
as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

# sudo_write <archivo> <contenido>: escribe un archivo del sistema (idempotente).
sudo_write() {
  local file="$1" content="$2"
  if [ -f "$file" ] && [ "$(cat "$file")" = "$content" ]; then return 1; fi  # 1 = sin cambios
  if [ "$DRY_RUN" = 1 ]; then dry "escribir $file"; return 0; fi
  info "> escribir $file"
  printf '%s\n' "$content" | as_root tee "$file" >/dev/null
}

# select_pkgs <archivo>: imprime los paquetes que aplican según PROFILE y SKIP_GUI.
select_pkgs() {
  local group gui pkg
  while read -r group gui pkg _; do
    case "$group" in ''|\#*) continue ;; esac
    [ "$group" = full ] && [ "$PROFILE" != full ] && continue
    [ "$group" = extra ] && [ "$PROFILE" = minimal ] && continue
    [ "$gui" = gui ] && [ "$SKIP_GUI" = 1 ] && continue
    printf '%s\n' "$pkg"
  done < "$1"
}

# fetch_key <url> <ruta-llave>: descarga una llave GPG (armada o binaria) a un keyring.
fetch_key() {
  local url="$1" keyring="$2" tmp
  if [ "$DRY_RUN" = 1 ]; then dry "llave $url -> $keyring"; return 0; fi
  tmp="$(mktemp)"
  curl -fsSL "$url" -o "$tmp"
  as_root install -d -m 0755 "$(dirname "$keyring")"
  if grep -q 'BEGIN PGP' "$tmp"; then as_root gpg --dearmor --yes -o "$keyring" "$tmp"
  else as_root install -m 0644 "$tmp" "$keyring"; fi
  as_root chmod 0644 "$keyring"
  rm -f "$tmp"
}

# ---------- Repos (llamados desde packages/repos/*.sh) ----------
REPOS_CHANGED=0

apt_repo() {
  local name="$1" keyring="$2" gui="$3" key_url="$4" line="$5" arch
  [ "$gui" = 1 ] && [ "$SKIP_GUI" = 1 ] && return 0
  arch="$(dpkg --print-architecture 2>/dev/null || echo amd64)"
  [ -s "$keyring" ] || { fetch_key "$key_url" "$keyring"; REPOS_CHANGED=1; }
  if sudo_write "/etc/apt/sources.list.d/$name.list" "deb [arch=$arch signed-by=$keyring] $line"; then REPOS_CHANGED=1
  else info "repo $name: ya configurado"; fi
}

dnf_repo() {
  local name="$1" gui="$2" baseurl="$3" gpgkey="$4"
  [ "$gui" = 1 ] && [ "$SKIP_GUI" = 1 ] && return 0
  if sudo_write "/etc/yum.repos.d/$name.repo" "[$name]
name=$name
baseurl=$baseurl
enabled=1
gpgcheck=1
gpgkey=$gpgkey"; then REPOS_CHANGED=1; else info "repo $name: ya configurado"; fi
}

dnf_repofile() {
  local name="$1" gui="$2" url="$3" file
  file="/etc/yum.repos.d/$name.repo"
  [ "$gui" = 1 ] && [ "$SKIP_GUI" = 1 ] && return 0
  if [ -f "$file" ]; then info "repo $name: ya configurado"; return 0; fi
  if [ "$DRY_RUN" = 1 ]; then dry "repo $url -> $file"; return 0; fi
  curl -fsSL "$url" | as_root tee "$file" >/dev/null
  REPOS_CHANGED=1
}

# ---------- Instalaciones por SO ----------

install_apt() {
  sudo_run apt-get update -qq
  sudo_run apt-get install -y curl ca-certificates gnupg   # necesarios para añadir repos
  # Evita que el postinstall de VS Code añada un segundo repo de Microsoft.
  [ "$DRY_RUN" = 1 ] || echo "code code/add-microsoft-repo boolean false" | as_root debconf-set-selections
  . "$PKG_DIR/repos/apt.sh"
  [ "$REPOS_CHANGED" = 1 ] && sudo_run apt-get update -qq
  # shellcheck disable=SC2046
  sudo_run apt-get install -y $(select_pkgs "$PKG_DIR/apt.txt")   # install también actualiza
  [ "$SKIP_GUI" = 1 ] || install_obsidian_deb
}

install_dnf() {
  . "$PKG_DIR/repos/dnf.sh"
  local pkgs; pkgs="$(select_pkgs "$PKG_DIR/dnf.txt" | tr '\n' ' ')"
  # shellcheck disable=SC2086
  sudo_run dnf install -y $pkgs
  # shellcheck disable=SC2086
  sudo_run dnf upgrade -y $pkgs
}

install_flatpaks() {
  [ "$SKIP_GUI" = 1 ] && return 0
  has flatpak || [ "$DRY_RUN" = 1 ] || { warn "flatpak no disponible; se omiten apps Flatpak."; return 0; }
  sudo_run flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  local group distros id
  while read -r group distros id _; do
    case "$group" in ''|\#*) continue ;; esac
    [ "$group" = full ] && [ "$PROFILE" != full ] && continue
    case ",$distros," in *",$OS,"*|*",all,"*) ;; *) continue ;; esac
    sudo_run flatpak install -y --noninteractive flathub "$id"
    sudo_run flatpak update -y --noninteractive "$id"
  done < "$PKG_DIR/flatpak.txt"
}

# Obsidian en Debian: .deb oficial de GitHub (el CLI de Obsidian funciona mejor fuera del sandbox).
# TODO: verificar en Debian/Ubuntu.
install_obsidian_deb() {
  local api="https://api.github.com/repos/obsidianmd/obsidian-releases/releases/latest" latest current url tmp
  if [ "$DRY_RUN" = 1 ]; then dry "instalar/actualizar Obsidian (.deb oficial, última versión)"; return 0; fi
  latest="$(curl -fsSL "$api" | sed -n 's/.*"tag_name": *"v\{0,1\}\([^"]*\)".*/\1/p' | head -1)"
  current="$(dpkg-query -W -f='${Version}' obsidian 2>/dev/null || true)"
  if [ -n "$latest" ] && [ "$current" = "$latest" ]; then ok "Obsidian $current ya es la última."; return 0; fi
  url="$(curl -fsSL "$api" | grep -o "https://[^\"]*_$(dpkg --print-architecture)\.deb" | head -1)"
  [ -n "$url" ] || { warn "No encontré el .deb de Obsidian para esta arquitectura."; return 0; }
  tmp="$(mktemp -d)"; curl -fsSL "$url" -o "$tmp/obsidian.deb"
  sudo_run apt-get install -y "$tmp/obsidian.deb"; rm -rf "$tmp"
}

# JetBrainsMono Nerd Font en Linux (en macOS va por Brewfile).
install_nerd_font_linux() {
  [ "$SKIP_GUI" = 1 ] && return 0
  local dir="$HOME/.local/share/fonts/JetBrainsMonoNerd"
  if [ "$MODE" != update ] && ls "$dir"/*.ttf >/dev/null 2>&1; then ok "JetBrainsMono Nerd Font ya instalada."; return 0; fi
  run mkdir -p "$dir"
  run sh -c "curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz | tar -xJ -C '$dir'"
  run fc-cache -f "$dir"
}

# chezmoi en Linux: instalador oficial en ~/.local/bin (las distros traen versiones viejas).
install_chezmoi_linux() {
  if has chezmoi; then [ "$MODE" = update ] && run chezmoi upgrade; ok "chezmoi presente."; return 0; fi
  run sh -c 'curl -fsLS get.chezmoi.io | sh -s -- -b "$HOME/.local/bin"'
}

# Opcionales (--full) que en Linux sólo tienen instalador oficial por script.
install_full_extras_linux() {
  [ "$PROFILE" = full ] || return 0
  has ollama && [ "$MODE" != update ] || run sh -c 'curl -fsSL https://ollama.com/install.sh | sh'
}

# Herdr (app para trabajar con agentes): instalador oficial, que verifica el SHA-256.
# En macOS sólo hay versión para Apple Silicon. Si falla, sólo avisa. Después se actualiza solo.
# TODO: verificar en macOS y en Debian/Ubuntu y Fedora.
herdr_installed() { [ -d "$HOME/Applications/Herdr.app" ] || [ -d /Applications/Herdr.app ] || [ -e "$HOME/.local/bin/herdr-app" ]; }
install_herdr() {
  if [ "$SKIP_GUI" = 1 ]; then info "– Herdr: GUI omitida por --skip-gui"; return 0; fi
  if herdr_installed; then ok "Herdr presente (se actualiza solo)."; return 0; fi
  run sh -c 'curl -fsSL https://releases.herdr.dev/app/install.sh | sh' || true
  [ "$DRY_RUN" = 1 ] && return 0
  if herdr_installed; then ok "Herdr listo."; else warn "Herdr no se instaló (revisa el log)."; fi
}

install_brew() {
  if has brew; then ok "Homebrew disponible."
  elif [ "$DRY_RUN" = 1 ]; then dry "instalar Homebrew (instalador oficial, NONINTERACTIVE=1)"; return 0
  else run env NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  # Cargar brew en esta sesión (Apple Silicon o Intel).
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && eval "$("$b" shellenv)" && break; done
}

install_brewfile() {
  run env DEV_ENV_TIER="$PROFILE" DEV_ENV_SKIP_GUI="$SKIP_GUI" brew bundle --file="$PKG_DIR/Brewfile"
}

# Punto de entrada de la capa 1.
install_layer1() {
  case "$OS" in
    debian) install_apt;  install_flatpaks; install_nerd_font_linux; install_chezmoi_linux; install_full_extras_linux ;;
    fedora) install_dnf;  install_flatpaks; install_nerd_font_linux; install_chezmoi_linux; install_full_extras_linux ;;
    macos)  install_brewfile ;;
  esac
  install_herdr
}
