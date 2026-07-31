#!/usr/bin/env bash
set -euo pipefail

dotfiles_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Dotfile components to install. Comment out a component to skip that
# configuration group. zsh, zprofile, and p10k are managed by zsh/install.sh.
dotfile_components=(
  nvim      # ~/.config/nvim
  zsh       # ~/.zshrc
  zprofile  # ~/.zprofile
  p10k      # ~/.p10k.zsh and the Powerlevel10k checkout
  home      # ~/.aliases, ~/.inputrc, ~/.gitconfig, ~/.gitignore_global
  vim       # ~/.vimrc and native Vim plugins
  tmux      # ~/.tmux.conf and ~/.config/tmux companion files
  workmux   # ~/.config/workmux/config.yaml
  lig       # ~/.config/lig/config.toml
  ghostty   # Ghostty terminal configuration
  pi        # ~/.pi global Pi configuration and packages
)

component_enabled() {
  local component

  for component in "${dotfile_components[@]}"; do
    if [[ "${component}" == "$1" ]]; then
      return 0
    fi
  done

  return 1
}

run_component_install() {
  local component="$1"
  local script="${dotfiles_root}/${component}/install.sh"

  if [[ ! -x "${script}" ]]; then
    printf 'Error: install script not found or not executable: %s\n' "${script}" >&2
    return 1
  fi

  "${script}"
}

if component_enabled nvim; then
  run_component_install nvim
fi

zsh_components=()
component_enabled zsh && zsh_components+=(zsh)
component_enabled zprofile && zsh_components+=(zprofile)
component_enabled p10k && zsh_components+=(p10k)
if (( ${#zsh_components[@]} > 0 )); then
  "${dotfiles_root}/zsh/install.sh" "${zsh_components[@]}"
fi

if component_enabled home; then
  run_component_install home
fi
if component_enabled vim; then
  run_component_install vim
fi
if component_enabled tmux; then
  run_component_install tmux
fi
if component_enabled workmux; then
  run_component_install workmux
fi
if component_enabled lig; then
  run_component_install lig
fi
if component_enabled ghostty; then
  run_component_install ghostty
fi
if component_enabled pi; then
  run_component_install pi
fi
