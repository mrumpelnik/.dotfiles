#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

initialize_install

require_source "${component_root}"
install_component_dependencies nvim
config_home="${XDG_CONFIG_HOME:-${DOTFILES_HOME}/.config}"
mkdir -p "${config_home}"
install_link "${component_root}" "${config_home}/nvim" "nvim"
