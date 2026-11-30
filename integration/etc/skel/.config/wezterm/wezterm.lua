-- ~/.config/wezterm/wezterm.lua — NicoOS 27 Extreme
--
-- Configurazione minima e sovrascrivibile: WezTerm conserva tutte le sue
-- funzioni (schede, pannelli, ricerca, multiplexer). Qui si impostano solo
-- font, colori NicoOS e la shell predefinita.

local wezterm = require 'wezterm'

return {
  default_prog = { '/usr/bin/zsh', '-l' },
  font = wezterm.font_with_fallback {
    'JetBrainsMono Nerd Font',
    'DejaVu Sans Mono',
  },
  font_size = 10.5,
  enable_wayland = true,
  enable_tab_bar = true,
  hide_tab_bar_if_only_one_tab = false,
  use_fancy_tab_bar = true,
  window_padding = { left = 10, right = 10, top = 8, bottom = 8 },
  window_background_opacity = 0.96,
  colors = {
    foreground = '#e6edf3',
    background = '#0b0f14',
    cursor_bg = '#e3272b',
    cursor_border = '#e3272b',
    cursor_fg = '#ffffff',
    selection_bg = '#e3272b',
    selection_fg = '#ffffff',
    ansi = {
      '#161c24', '#e35d6a', '#6fcf97', '#e3c46a',
      '#6aa9ff', '#c792ea', '#66d9e8', '#d8dee9',
    },
    brights = {
      '#2b3542', '#ff7b86', '#8ee3b5', '#f4d98a',
      '#8bc1ff', '#e0b0ff', '#8be9f2', '#ffffff',
    },
  },
  keys = {
    { key = 't', mods = 'CTRL|SHIFT', action = wezterm.action.SpawnTab 'CurrentPaneDomain' },
    { key = 'w', mods = 'CTRL|SHIFT', action = wezterm.action.CloseCurrentTab { confirm = true } },
    { key = 'd', mods = 'CTRL|SHIFT', action = wezterm.action.SplitHorizontal { domain = 'CurrentPaneDomain' } },
    { key = 'e', mods = 'CTRL|SHIFT', action = wezterm.action.SplitVertical { domain = 'CurrentPaneDomain' } },
    { key = 'f', mods = 'CTRL|SHIFT', action = wezterm.action.Search 'CurrentSelectionOrEmptyString' },
  },
}
