# Guide

This repository is a modular personal dotfiles collection. Each component owns
its configuration and, where needed, `install.sh`/`update.sh`:

- `home/` — common home files
- `zsh/` — shell, Powerlevel10k, and fzf-tab
- `vim/`, `nvim/` — Vim/Neovim config and plugins
- `tmux/`, `workmux/`, `ghostty/`, `lig/` — terminal/session tools
- `pi/` — Pi settings, packages, extensions, themes, and prompts
- `themes/` — canonical shared theme metadata
- `scripts/` — shared installer/update helpers

Root `install.sh` and `update.sh` orchestrate components. Component scripts
may modify the real home directory, dependencies, plugin checkouts, lockfiles,
and generated state; read them before running. `./update.sh` updates Pi,
Neovim, Vim, fzf-tab, and Powerlevel10k; `--clean` resets/removes managed Git
checkouts and is destructive—use only when requested.

## Change rules

- Read the nearest `README.md` before working in a component.
- Keep changes focused; preserve style and executable permissions.
- Keep `themes/theme.conf` and all affected theme adapters synchronized.
- When adding, changing, or removing a component, search its config, scripts,
docs, dependencies, symlinks, and installed artifacts. Remove only clearly
owned artifacts; report uncertain leftovers.
- Do not commit secrets, generated files, backups, machine-specific data, or
live-home state unless explicitly required. Pi's package trees, caches,
sessions, credentials, and plugin checkouts are generated/live state.
- Pi's `settings.json` is the tracked package manifest and may be changed by
Pi's package commands; review such changes.

## Validation

Run relevant checks after changes: `bash -n` or `zsh -n` for shell scripts,
`git diff --check`, and focused configuration/plugin checks when available.
Report skipped checks and any update/install side effects.
