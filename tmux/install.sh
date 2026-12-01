#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

initialize_install

tmux_files=(
  tmux.conf
  tmux-dark.conf
  tmux-light.conf
  tmux-desktop.sh
  tmux-fzf.sh
  tmux-open-picker.sh
  tmux-session-switcher.sh
  tmux-zoxide-window.sh
  tmux-project.sh
)

for tmux_file in "${tmux_files[@]}"; do
  require_source "${component_root}/${tmux_file}"
done

install_component_dependencies tmux

mkdir -p "${DOTFILES_HOME}/.config"
install_link "${component_root}" "${DOTFILES_HOME}/.config/tmux" "tmux config directory"
install_link "${component_root}/tmux.conf" "${DOTFILES_HOME}/.tmux.conf" ".tmux.conf"
