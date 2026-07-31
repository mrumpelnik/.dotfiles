#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

require_source "${component_root}/config.ghostty"
ghostty_target="${DOTFILES_HOME}/Library/Application Support/com.mitchellh.ghostty/config.ghostty"
mkdir -p "$(dirname -- "${ghostty_target}")"
install_link "${component_root}/config.ghostty" "${ghostty_target}" "Ghostty config"
