# Repos de terceros para apt (lo carga lib/packages.sh).
# apt_repo <archivo.list> <ruta-llave> <gui:0|1> <url-llave> "<uri> <suite> <componentes>"
# Nombres de archivo/llave iguales a la doc oficial de cada proyecto, para que sus
# postinstall no creen un repo duplicado con otro signed-by.
# TODO: verificar en Debian/Ubuntu.
apt_repo mise        /etc/apt/keyrings/mise-archive-keyring.gpg       0 https://mise.jdx.dev/gpg-key.pub "https://mise.jdx.dev/deb stable main"
apt_repo github-cli  /etc/apt/keyrings/githubcli-archive-keyring.gpg  0 https://cli.github.com/packages/githubcli-archive-keyring.gpg "https://cli.github.com/packages stable main"
apt_repo warpdotdev  /etc/apt/keyrings/warpdotdev.gpg                 1 https://releases.warp.dev/linux/keys/warp.asc "https://releases.warp.dev/linux/deb stable main"
apt_repo wezterm     /usr/share/keyrings/wezterm-fury.gpg             1 https://apt.fury.io/wez/gpg.key "https://apt.fury.io/wez/ * *"
apt_repo vscode      /etc/apt/keyrings/packages.microsoft.gpg         1 https://packages.microsoft.com/keys/microsoft.asc "https://packages.microsoft.com/repos/code stable main"
