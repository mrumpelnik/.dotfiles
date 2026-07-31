#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

brew_packages=(
  kevengoncalves/tap/lig
)

require_source "${component_root}/config.toml"
require_source "${component_root}/specs/git.json"
install_brew_packages "${brew_packages[@]}"
mkdir -p "${DOTFILES_HOME}/.config/lig/specs"
install_link "${component_root}/config.toml" "${DOTFILES_HOME}/.config/lig/config.toml" "lig config"
install_link "${component_root}/specs/git.json" "${DOTFILES_HOME}/.config/lig/specs/git.json" "lig git spec"
