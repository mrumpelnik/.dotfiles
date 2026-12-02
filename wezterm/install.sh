#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

initialize_install
show_install_notes wezterm
require_source "${component_root}/wezterm.lua"
config_dir="${XDG_CONFIG_HOME:-${DOTFILES_HOME}/.config}/wezterm"
mkdir -p "${config_dir}"
install_link "${component_root}/wezterm.lua" "${config_dir}/wezterm.lua" "WezTerm config"
