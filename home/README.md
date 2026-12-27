# Common home configuration

Run `./home/install.sh` from the repository root to install the shared aliases,
Readline settings, Git configuration, global Git ignore rules, and Lazygit theme. Missing
command-line dependencies come from Homebrew, Fedora, or Arch.

## Lazygit appearance

`lazygit.yml` uses the shared Zenwritten palette from `themes/theme.conf`.
Lazygit 0.69+ selects its light or dark variant from the terminal's background;
if the terminal does not report it, Lazygit defaults to dark. The terminal
supplies the background color, so use the matching Ghostty theme.

The installer links it to `${XDG_CONFIG_HOME}/lazygit/config.yml` when that
variable is set, otherwise `~/Library/Application Support/lazygit/config.yml`
on macOS or `~/.config/lazygit/config.yml` on Linux. Existing configuration is
backed up using the normal installer rules; merge any personal settings into
the managed config if needed. Explicit `LG_CONFIG_FILE` overrides and legacy
`jesseduffield/lazygit` directories are not managed by this installer.
Restart Lazygit after installing. This applies to both standalone Lazygit and
the tmux popup.

The native diff renderer shows line numbers. Context remains at Lazygit's
normal default: unchanged lines surrounding each change. Use `}` / `{` to
increase/decrease that context, or `&` to toggle showing the whole file.

## Machine-local Git identity

The shared Git configuration includes `~/.gitconfig.local`. If the local
file is missing, the installer takes your name and email from the existing
global Git configuration or prompts for missing values in a terminal. For an
unattended install, provide missing values with `DOTFILES_GIT_NAME` and
`DOTFILES_GIT_EMAIL`. The installer writes the identity with owner-only
permissions, leaves an existing local file untouched, and stops before
replacing configuration links if it cannot collect both values. Prior global
Git configuration is backed up in `old/`; migrate any other settings you want
to keep into the local file.

The local file lives outside this repository and must not be committed. Edit
your identity later with:

```bash
git config --file ~/.gitconfig.local user.name "Your Name"
git config --file ~/.gitconfig.local user.email "you@example.com"
```

You can also add other machine-specific Git settings there. The include comes
last in the shared configuration so local settings can override shared defaults.
Repository-local Git settings still take precedence over global settings.
