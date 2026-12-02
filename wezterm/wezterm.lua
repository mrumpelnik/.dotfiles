local wezterm = require 'wezterm'
local act = wezterm.action
local config = wezterm.config_builder()

config.font = wezterm.font 'CommitMono Nerd Font'
config.font_size = 13
config.harfbuzz_features = { 'calt=0', 'liga=0', 'dlig=0' }
config.initial_cols = 120
config.initial_rows = 35
config.window_padding = { left = 8, right = 8, top = 8, bottom = 8 }
config.hide_mouse_cursor_when_typing = true
-- WezTerm counts lines; Ghostty's scrollback-limit counts bytes.
config.scrollback_lines = 100000
config.window_close_confirmation = 'AlwaysPrompt'
config.default_cursor_style = 'SteadyBlock'

-- Keep native tabs accessible (instead of forwarding tab shortcuts to tmux).
config.hide_tab_bar_if_only_one_tab = true
if wezterm.target_triple:find('apple') then
  config.window_decorations = 'RESIZE'
end

-- Zenwritten palettes, matching Ghostty and themes/theme.conf.
config.color_schemes = {
  ['Zenwritten Dark'] = {
    foreground = '#bbbbbb',
    background = '#191919',
    cursor_bg = '#c9c9c9',
    cursor_border = '#c9c9c9',
    cursor_fg = '#191919',
    selection_bg = '#404040',
    selection_fg = '#bbbbbb',
    ansi = {
      '#191919', '#de6e7c', '#819b69', '#b77e64',
      '#6099c0', '#b279a7', '#66a5ad', '#bbbbbb',
    },
    brights = {
      '#4a4546', '#e8838f', '#8bae68', '#d68c67',
      '#61abda', '#cf86c1', '#65b8c1', '#8e8e8e',
    },
  },
  ['Zenwritten Light'] = {
    foreground = '#353535',
    background = '#eeeeee',
    cursor_bg = '#353535',
    cursor_border = '#353535',
    cursor_fg = '#eeeeee',
    selection_bg = '#d7d7d7',
    selection_fg = '#353535',
    ansi = {
      '#eeeeee', '#a8334c', '#4f6c31', '#944927',
      '#286486', '#88507d', '#3b8992', '#353535',
    },
    brights = {
      '#aca9a9', '#94253e', '#3f5a22', '#803d1c',
      '#1d5573', '#7b3b70', '#2b747c', '#5c5c5c',
    },
  },
}
local appearance = wezterm.gui and wezterm.gui.get_appearance() or 'Light'
config.color_scheme = appearance:find('Dark') and 'Zenwritten Dark' or 'Zenwritten Light'

wezterm.on('gui-startup', function(cmd)
  local _, _, window = wezterm.mux.spawn_window(cmd or {})
  window:gui_window():maximize()
end)

config.keys = {
  -- Command shortcuts on macOS (Windows may intercept SUPER shortcuts).
  { key = 'c', mods = 'SUPER', action = act.CopyTo 'Clipboard' },
  { key = 'v', mods = 'SUPER', action = act.PasteFrom 'Clipboard' },
  { key = 't', mods = 'SUPER', action = act.SpawnTab 'CurrentPaneDomain' },
  { key = 'w', mods = 'SUPER', action = act.CloseCurrentTab { confirm = true } },
  { key = '[', mods = 'SUPER|SHIFT', action = act.ActivateTabRelative(-1) },
  { key = ']', mods = 'SUPER|SHIFT', action = act.ActivateTabRelative(1) },
  { key = 'n', mods = 'SUPER', action = act.SpawnWindow },
  { key = 'f', mods = 'SUPER', action = act.Search 'CurrentSelectionOrEmptyString' },
  { key = '=', mods = 'SUPER', action = act.IncreaseFontSize },
  { key = '-', mods = 'SUPER', action = act.DecreaseFontSize },
  { key = '0', mods = 'SUPER', action = act.ResetFontSize },

  -- Leave unmodified Ctrl shortcuts to the shell.
  { key = 'c', mods = 'CTRL', action = act.DisableDefaultAssignment },
  { key = 'v', mods = 'CTRL', action = act.DisableDefaultAssignment },
  { key = 'z', mods = 'CTRL', action = act.DisableDefaultAssignment },
  { key = 'a', mods = 'CTRL', action = act.DisableDefaultAssignment },
  { key = 'e', mods = 'CTRL', action = act.DisableDefaultAssignment },
}

-- Provide the same actions with Ctrl+Shift on Windows without taking Ctrl+C,
-- Ctrl+Z, etc. away from the shell. No Zsh/tmux dependency on Windows.
if wezterm.target_triple:find('windows') then
  local windows_keys = {}
  for _, binding in ipairs(config.keys) do
    if binding.mods:find('SUPER', 1, true) then
      windows_keys[#windows_keys + 1] = {
        key = binding.key,
        mods = 'CTRL|SHIFT',
        action = binding.action,
      }
    end
  end
  for _, binding in ipairs(windows_keys) do
    config.keys[#config.keys + 1] = binding
  end
end

return config
