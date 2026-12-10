#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"
# shellcheck source=web-tools.sh
source "${component_root}/web-tools.sh"

web_requested=false
usage() {
  printf '%s\n' 'Usage: nvim/install.sh [--web]' '' \
    'Install Neovim configuration and dependencies.' \
    '  --web  Also install Node.js, web language servers, TypeScript, Biome, and the JavaScript debugger.'
}

if (( $# > 1 )); then
  usage >&2
  exit 2
fi
case "${1:-}" in
  '') ;;
  --web) web_requested=true ;;
  --help|-h) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

initialize_install

require_source "${component_root}"
install_component_dependencies nvim
if [[ "${web_requested}" == true ]]; then
  install_component_dependencies nvim-web
  packages=()
  if ! command -v vscode-eslint-language-server >/dev/null 2>&1 || ! command -v vscode-json-language-server >/dev/null 2>&1; then
    packages+=(vscode-langservers-extracted)
  fi
  if ! command -v graphql-lsp >/dev/null 2>&1; then
    packages+=(graphql-language-service-cli)
  fi
  if ! command -v docker-langserver >/dev/null 2>&1; then
    packages+=(dockerfile-language-server-nodejs)
  fi
  if ! command -v docker-compose-langserver >/dev/null 2>&1; then
    packages+=(@microsoft/compose-language-service)
  fi
  if ! command -v biome >/dev/null 2>&1; then
    packages+=(@biomejs/biome)
  fi
  install_nvim_web_tools ${packages[@]+"${packages[@]}"}
  install_nvim_js_debug
  for server in vscode-eslint-language-server graphql-lsp \
    docker-langserver docker-compose-langserver vscode-json-language-server biome; do
    if ! command -v "${server}" >/dev/null 2>&1; then
      printf 'Error: %s is unavailable on PATH after installation.\n' "${server}" >&2
      exit 1
    fi
  done
  printf '%s\n' 'Web language servers are ready. Keep ~/.local/bin on your Neovim PATH.'
fi
config_home="${XDG_CONFIG_HOME:-${DOTFILES_HOME}/.config}"
mkdir -p "${config_home}"
install_link "${component_root}" "${config_home}/nvim" "nvim"
