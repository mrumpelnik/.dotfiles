#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

# External tools used by the Neovim configuration and its project workflows.
brew_packages=(
  xcode-build-server
  ripgrep
  jq
  clang-format
  imagemagick
  swiftlint
  fd
)

require_source "${component_root}"
install_brew_packages "${brew_packages[@]}"
mkdir -p "${DOTFILES_HOME}/.config"
install_link "${component_root}" "${DOTFILES_HOME}/.config/nvim" "nvim"
