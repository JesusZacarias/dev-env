# Repos de terceros para dnf (lo carga lib/packages.sh).
# dnf_repofile <nombre> <gui:0|1> <url de un .repo>          (el proyecto publica su .repo)
# dnf_repo     <nombre> <gui:0|1> <baseurl> <url-llave-gpg>  (lo escribimos nosotros)
# TODO: verificar en Fedora.
FEDORA_VER="$(rpm -E %fedora 2>/dev/null || echo 0)"
dnf_repofile gh-cli  0 https://cli.github.com/packages/rpm/gh-cli.repo
dnf_repofile mise    0 https://mise.jdx.dev/rpm/mise.repo
dnf_repo     warpdotdev 1 https://releases.warp.dev/linux/rpm/stable https://releases.warp.dev/linux/keys/warp.asc
dnf_repo     vscode  1 https://packages.microsoft.com/yumrepos/vscode https://packages.microsoft.com/keys/microsoft.asc
dnf_repofile wezterm 1 "https://copr.fedorainfracloud.org/coprs/wezfurlong/wezterm-nightly/repo/fedora-$FEDORA_VER/wezfurlong-wezterm-nightly-fedora-$FEDORA_VER.repo"
