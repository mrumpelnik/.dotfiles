#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

source "${DOTFILES_ROOT}/scripts/git-identity.sh"
initialize_install

home_files=(aliases inputrc gitconfig gitignore_global)

for home_file in "${home_files[@]}"; do
  require_source "${component_root}/${home_file}"
done

require_source "${component_root}/lazygit.yml"

collect_git_identity
install_component_dependencies home
write_git_identity

for home_file in "${home_files[@]}"; do
  install_link "${component_root}/${home_file}" "${DOTFILES_HOME}/.${home_file}" ".${home_file}"
done

if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
  lazygit_config_dir="${XDG_CONFIG_HOME}/lazygit"
elif [[ "${DOTFILES_PLATFORM}" == macos ]]; then
  lazygit_config_dir="${DOTFILES_HOME}/Library/Application Support/lazygit"
else
  lazygit_config_dir="${DOTFILES_HOME}/.config/lazygit"
fi
mkdir -p "${lazygit_config_dir}"
install_link "${component_root}/lazygit.yml" "${lazygit_config_dir}/config.yml" "Lazygit config"
