#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

# Pi's CLI and subagents package require Node.js/npm and tmux.
brew_packages=(node tmux)

pi_agent_dir="${PI_CODING_AGENT_DIR:-${DOTFILES_HOME}/.pi/agent}"

# Pi expands a leading ~ in PI_CODING_AGENT_DIR; mirror that behavior here.
if [[ "${pi_agent_dir}" == "~" ]]; then
  pi_agent_dir="${DOTFILES_HOME}"
elif [[ "${pi_agent_dir}" == "~/"* ]]; then
  pi_agent_dir="${DOTFILES_HOME}/${pi_agent_dir:2}"
fi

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

install_pi_cli() {
  local brew_prefix

  if ! command -v tmux >/dev/null 2>&1; then
    install_brew_packages tmux
  fi

  if ! command -v npm >/dev/null 2>&1; then
    if ! command -v brew >/dev/null 2>&1; then
      printf 'Error: npm is required to install Pi; Homebrew is unavailable to install Node.\n' >&2
      return 1
    fi

    printf '%s\n' 'Installing Node.js through Homebrew for Pi...'
    install_brew_packages "${brew_packages[@]}"
    brew_prefix="$(brew --prefix)"
    export PATH="${brew_prefix}/bin:${PATH}"
  fi

  if ! command -v npm >/dev/null 2>&1; then
    printf 'Error: npm is still unavailable after installing Node.js.\n' >&2
    return 1
  fi

  if ! command -v node >/dev/null 2>&1 || ! node -e '
    const [major, minor] = process.versions.node.split(".").map(Number);
    process.exit(major > 22 || (major === 22 && minor >= 6) ? 0 : 1);
  ' >/dev/null 2>&1; then
    printf 'Error: Pi requires Node.js 22.6 or newer.\n' >&2
    return 1
  fi

  if command -v pi >/dev/null 2>&1; then
    printf '%s\n' 'Updating Pi and its packages to the newest releases...'
    pi update --all
  else
    printf '%s\n' 'Installing the newest Pi release...'
    npm install --global --ignore-scripts '@earendil-works/pi-coding-agent@latest'
    printf '%s\n' 'Installing Pi packages...'
    pi update --all
  fi
}

install_pi_resources
install_pi_cli
# A first-time package install may create the package after the update.
install_subagents_config
