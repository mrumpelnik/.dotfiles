#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

# workmux runs inside tmux sessions.
brew_packages=(
  raine/workmux/workmux
  tmux
)

require_source "${component_root}/config.yaml"
install_brew_packages "${brew_packages[@]}"
mkdir -p "${DOTFILES_HOME}/.config/workmux"
install_link "${component_root}/config.yaml" "${DOTFILES_HOME}/.config/workmux/config.yaml" "workmux config"
