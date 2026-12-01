#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

source "${component_root}/paths.sh"
initialize_install

required_sources=(
  "${component_root}/settings.json"
  "${component_root}/APPEND_SYSTEM.md"
  "${component_root}/extensions/simple-footer.ts"
  "${component_root}/themes/zenwritten-dark.json"
  "${component_root}/themes/zenwritten-light.json"
  "${component_root}/pi-caffeinate.json"
  "${component_root}/subagents-config.json"
)

for source in "${required_sources[@]}"; do
  require_source "${source}"
done

install_pi_resources() {
  mkdir -p "${pi_agent_dir}/extensions" "${pi_agent_dir}/themes"

  install_link "${component_root}/settings.json" "${pi_agent_dir}/settings.json" "Pi settings"
  install_link "${component_root}/APPEND_SYSTEM.md" "${pi_agent_dir}/APPEND_SYSTEM.md" "Pi system prompt"
  install_link "${component_root}/extensions/simple-footer.ts" "${pi_agent_dir}/extensions/simple-footer.ts" "Pi footer extension"
  install_link "${component_root}/themes/zenwritten-dark.json" "${pi_agent_dir}/themes/zenwritten-dark.json" "Pi dark theme"
  install_link "${component_root}/themes/zenwritten-light.json" "${pi_agent_dir}/themes/zenwritten-light.json" "Pi light theme"
  install_link "${component_root}/pi-caffeinate.json" "${pi_agent_dir}/pi-caffeinate.json" "Pi caffeinate settings"
}

install_subagents_config() {
  local config_dir="${pi_agent_dir}/pi-subagents"
  local config_target="${config_dir}/config.json"

  mkdir -p "${config_dir}"
  install_link "${component_root}/subagents-config.json" "${config_target}" "Pi subagents status config"
}

# Check the lowest existing parent for paths npm may need to create.
prefix_writable() {
  local path="$1"
  while [[ ! -e "${path}" && ! -L "${path}" && "${path}" != / ]]; do
    path="$(dirname -- "${path}")"
  done
  [[ -d "${path}" && -w "${path}" ]]
}

install_pi_cli() {
  local prefix
  if ! command -v pi >/dev/null 2>&1; then
    prefix="$(npm prefix --global)"
    if [[ ":${PATH}:" != *":${prefix}/bin:"* ]] ||
      ! prefix_writable "${prefix}/lib/node_modules" || ! prefix_writable "${prefix}/bin"; then
      prefix="${DOTFILES_HOME}/.local"
    fi
    printf 'Installing the newest Pi release at %s...\n' "${prefix}"
    # Keep npm configuration intact; select this prefix for this command only.
    npm install --global --prefix "${prefix}" --ignore-scripts '@earendil-works/pi-coding-agent@latest'
    hash -r
  fi

  printf '%s\n' 'Updating Pi and its packages to the newest releases...'
  pi update --all
}

show_install_notes pi
install_component_dependencies pi
install_pi_resources
install_pi_cli
# A first-time package install may create the package after the update.
install_subagents_config
