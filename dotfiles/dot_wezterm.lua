-- ~/.wezterm.lua — gestionado por dev-env (chezmoi). Mismo archivo en todos los SO.
-- Docs: https://wezterm.org/config/files.html
local wezterm = require 'wezterm'
local config = wezterm.config_builder()

config.font = wezterm.font 'JetBrainsMono Nerd Font'
config.font_size = 11.0
config.color_scheme = 'Tokyo Night'
config.window_padding = { left = 6, right = 6, top = 4, bottom = 4 }
config.hide_tab_bar_if_only_one_tab = true
config.scrollback_lines = 10000

-- En Windows abrir PowerShell 7; en Linux/macOS el shell por defecto del usuario.
if wezterm.target_triple:find 'windows' then
  config.default_prog = { 'pwsh.exe', '-NoLogo' }
end

return config
