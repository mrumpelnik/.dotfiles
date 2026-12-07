#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"
# shellcheck source=web-tools.sh
source "${component_root}/web-tools.sh"

nvim_config="${XDG_CONFIG_HOME:-${DOTFILES_HOME}/.config}/nvim"
nvim_plugin_root="${XDG_DATA_HOME:-${DOTFILES_HOME}/.local/share}/nvim/lazy"
clean_requested=false

usage() {
  cat <<'EOF'
Usage: update.sh [--clean]

Update Neovim plugins and repair any managed TypeScript fallback or JavaScript debug adapter.

By default, dirty Git checkouts are preserved and skipped. With --clean,
managed plugin checkouts are cleaned or reinstalled before they are updated.
EOF
}

if (( $# > 1 )); then
  usage >&2
  exit 2
fi

case "${1:-}" in
  '') ;;
  --clean) clean_requested=true ;;
  --help|-h)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

clean_neovim_plugins() {
  local plugin_path
  local plugin_name
  local plugin_paths=()

  if [[ ! -d "${nvim_plugin_root}" ]]; then
    return
  fi

  shopt -s nullglob
  plugin_paths=("${nvim_plugin_root}"/*)
  shopt -u nullglob

  for plugin_path in "${plugin_paths[@]}"; do
    if [[ ! -e "${plugin_path}/.git" ]] || ! git -C "${plugin_path}" rev-parse --git-dir >/dev/null 2>&1; then
      continue
    fi

    plugin_name="${plugin_path##*/}"
    printf 'Removing Neovim plugin checkout: %s\n' "${plugin_name}"
    rm -rf -- "${plugin_path}"
  done
}

ignore_generated_neovim_files() {
  local plugin_path
  local git_dir
  local exclude_file
  local plugin_paths=()

  if [[ ! -d "${nvim_plugin_root}" ]]; then
    return
  fi

  shopt -s nullglob
  plugin_paths=("${nvim_plugin_root}"/*)
  shopt -u nullglob

  for plugin_path in "${plugin_paths[@]}"; do
    if [[ ! -f "${plugin_path}/doc/tags" || ! -e "${plugin_path}/.git" ]]; then
      continue
    fi

    if ! git -C "${plugin_path}" rev-parse --git-dir >/dev/null 2>&1; then
      continue
    fi

    if git -C "${plugin_path}" ls-files --error-unmatch -- 'doc/tags' >/dev/null 2>&1; then
      continue
    fi

    # helptags generates this file inside plugin checkouts.
    git_dir="$(git -C "${plugin_path}" rev-parse --git-dir)"
    if [[ "${git_dir}" == /* ]]; then
      exclude_file="${git_dir}/info/exclude"
    else
      exclude_file="${plugin_path}/${git_dir}/info/exclude"
    fi

    if ! grep -Fxq 'doc/tags' "${exclude_file}" 2>/dev/null; then
      printf '%s\n' 'doc/tags' >> "${exclude_file}"
    fi
  done
}

initialize_install
if [[ "${NVIM_APPNAME:-nvim}" != nvim ]] || ! is_managed_link "${component_root}" "${nvim_config}"; then
  printf '%s\n' 'Skipping Neovim plugins: managed nvim config is not active' >&2
  exit 0
fi
if nvim_has_managed_js_debug; then
  if command -v node >/dev/null 2>&1; then
    install_nvim_js_debug
  else
    printf '%s\n' 'Skipping managed vscode-js-debug: Node.js is required' >&2
  fi
fi
if nvim_has_managed_typescript; then
  if dependency_ready node; then
    install_nvim_web_tools
  else
    printf '%s\n' 'Skipping managed TypeScript: Node.js >= 22.19 with npm is required' >&2
  fi
fi
if ! dependency_ready nvim; then
  printf '%s\n' 'Skipping Neovim plugins: Neovim >= 0.11.3 is required' >&2
  exit 0
fi
if [[ ! -d "${nvim_plugin_root}/lazy.nvim" ]]; then
  printf '%s\n' 'Skipping Neovim plugins: start Neovim once to install lazy.nvim' >&2
  exit 0
fi

if [[ "${clean_requested}" == true ]]; then
  clean_neovim_plugins
  printf '%s\n' 'Installing and updating Neovim plugins...'
  nvim --headless '+Lazy! sync' '+qa'
else
  printf '%s\n' 'Updating Neovim plugins...'
  nvim --headless '+Lazy! update' '+qa'
fi
ignore_generated_neovim_files
