#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

initialize_install
show_install_notes ghostty
require_source "${component_root}/shared.ghostty"
if [[ "${DOTFILES_PLATFORM}" == macos ]]; then
  require_source "${component_root}/config.ghostty"
  config_dir="${DOTFILES_HOME}/Library/Application Support/com.mitchellh.ghostty"
  mkdir -p "${config_dir}"
  install_link "${component_root}/shared.ghostty" "${config_dir}/shared.ghostty" "Ghostty shared config"
  install_link "${component_root}/config.ghostty" "${config_dir}/config.ghostty" "Ghostty config"
else
  config_dir="${XDG_CONFIG_HOME:-${DOTFILES_HOME}/.config}/ghostty"
  mkdir -p "${config_dir}"
  install_link "${component_root}/shared.ghostty" "${config_dir}/config.ghostty" "Ghostty config"
fi
