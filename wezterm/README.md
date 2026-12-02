# WezTerm

Config-only component for macOS, Fedora, and Arch Linux. Select `wezterm` in
`./install.sh`, or run `./wezterm/install.sh` directly. Install WezTerm and
CommitMono Nerd Font separately; the installer does not install either.

The installer links `wezterm.lua` to
`${XDG_CONFIG_HOME:-$HOME/.config}/wezterm/wezterm.lua`, backing up an existing
target in `old/`. An existing `~/.wezterm.lua` or `WEZTERM_CONFIG_FILE` override
can take precedence; remove or adjust it to use the managed config.

The config uses the shared Zenwritten light/dark palettes, native tabs,
Command shortcuts on macOS, and additional Ctrl+Shift bindings on Windows.
Windows can use the Lua file manually, but is not supported by the installer.
No Zsh or tmux dependency is required. Palette changes must stay synchronized
with `themes/theme.conf`. Config changes are live through the symlink, so no
update script is needed.
