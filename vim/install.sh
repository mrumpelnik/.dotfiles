#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

# External commands referenced by vimrc.
brew_packages=(
  fzf
  jq
)

vim_plugin_root="${DOTFILES_HOME}/.vim/pack/plugins/start"
lock_file="${component_root}/plugins.lock"

if [[ ! -f "${component_root}/vimrc" ]]; then
  printf 'Error: Vim configuration not found at %s\n' "${component_root}/vimrc" >&2
  exit 1
fi
if [[ ! -f "${lock_file}" ]]; then
  printf 'Error: Vim plugin lockfile not found at %s\n' "${lock_file}" >&2
  exit 1
fi

install_brew_packages "${brew_packages[@]}"

install_link "${component_root}/vimrc" "${DOTFILES_HOME}/.vimrc" ".vimrc"

install_vim_plugins() {
  local name
  local repository
  local commit
  local plugin_path
  local current_commit

  mkdir -p "${vim_plugin_root}"
  while IFS='|' read -r name repository commit; do
    if [[ -z "${name}" || "${name:0:1}" == "#" ]]; then
      continue
    fi

    plugin_path="${vim_plugin_root}/${name}"
    if [[ -e "${plugin_path}" || -L "${plugin_path}" ]]; then
      if [[ -d "${plugin_path}/.git" ]]; then
        current_commit="$(git -C "${plugin_path}" rev-parse HEAD 2>/dev/null || true)"
        if [[ "${current_commit}" == "${commit}" ]]; then
          printf 'Vim plugin %s is already locked at %s\n' "${name}" "${commit}"
        else
          printf 'Existing Vim plugin %s left unchanged (current %s, locked %s)\n' "${name}" "${current_commit:-unknown}" "${commit}"
        fi
      else
        printf 'Existing Vim plugin %s left unchanged: %s is not a Git checkout\n' "${name}" "${plugin_path}"
      fi
      continue
    fi

    printf 'Installing Vim plugin %s at %s\n' "${name}" "${commit}"
    git clone "${repository}" "${plugin_path}"
    git -C "${plugin_path}" checkout --detach "${commit}"
  done < "${lock_file}"
}

install_vim_plugins
