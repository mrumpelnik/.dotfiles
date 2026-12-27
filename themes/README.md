# Theme source of truth

The active target theme family and the shared terminal palette live in
[`theme.conf`](theme.conf). When changing themes, update that file first, then
update the small native adapters:

- Lazygit: `home/lazygit.yml` (Zenwritten light/dark UI; installed by `home/install.sh`)
- Vim: `vim/vimrc` and `vim/plugins.lock` (Zenwritten)
- Neovim: `nvim/lua/plugins/theme.lua` and `nvim/init.lua` (Zenwritten)
- tmux: `tmux/tmux.conf` (tmux 3.8 semantic palette) and
  `tmux/tmux-dark.conf` / `tmux/tmux-light.conf` (Zenwritten styles)
- Ghostty: `ghostty/shared.ghostty` (Zenwritten's built-in themes; add
  Ghostty-native files under `ghostty/themes/` only if the built-in palette no
  longer matches)
- Pi: `pi/settings.json` and `pi/themes/` (`zenwritten-light/zenwritten-dark`)

The adapters remain separate because YAML, Vimscript, Lua, tmux, Ghostty, and Pi
cannot all source the same configuration format directly. The manifest keeps
the theme identity and shared palette in one obvious place, while each adapter
uses the syntax and plugin or theme name its application requires.

tmux 3.8's `light-theme-*` and `dark-theme-*` colors are mapped from
`theme.conf` in `tmux/tmux.conf`; the two tmux style adapters use those semantic
names for menus, popups, panes, status, and mode UI. Keep the native palette
mapping synchronized when changing Zenwritten colors. The tmux-owned fzf
pickers receive a matching light/dark palette while retaining user
`FZF_DEFAULT_OPTS` overrides.

Ghostty's Zenwritten theme names resolve to themes bundled with the application.
If a future palette change requires a custom Ghostty theme, add native theme
files under `ghostty/themes/` and link that directory to
`~/.config/ghostty/themes`.
