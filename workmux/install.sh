#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

initialize_install

require_source "${component_root}/config.yaml"
install_component_dependencies workmux
mkdir -p "${DOTFILES_HOME}/.config/workmux"
install_link "${component_root}/config.yaml" "${DOTFILES_HOME}/.config/workmux/config.yaml" "workmux config"
