#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

# GNU command-line behavior used by the shell aliases.
brew_packages=(coreutils)

home_files=(aliases inputrc gitconfig gitignore_global)

for home_file in "${home_files[@]}"; do
  require_source "${component_root}/${home_file}"
done

# Keep Git identity machine-local and collect it before replacing ~/.gitconfig.
git_local_config="${DOTFILES_HOME}/.gitconfig.local"
if [[ ! -e "${git_local_config}" && ! -L "${git_local_config}" ]]; then
  if ! read -r -p 'Git user name: ' git_name || [[ -z "${git_name//[[:space:]]/}" ]]; then
    printf 'Error: Git user name is required to create %s.\n' "${git_local_config}" >&2
    exit 1
  fi
  if ! read -r -p 'Git user email: ' git_email || [[ -z "${git_email//[[:space:]]/}" ]]; then
    printf 'Error: Git user email is required to create %s.\n' "${git_local_config}" >&2
    exit 1
  fi
  (
    umask 077
    git config --file "${git_local_config}" user.name "${git_name}"
    git config --file "${git_local_config}" user.email "${git_email}"
  )
  printf 'Created machine-local Git identity: %s\n' "${git_local_config}"
fi

install_brew_packages "${brew_packages[@]}"

for home_file in "${home_files[@]}"; do
  install_link "${component_root}/${home_file}" "${DOTFILES_HOME}/.${home_file}" ".${home_file}"
done
