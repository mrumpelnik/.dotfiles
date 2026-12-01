#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

# Completion plugin sourced by zshrc.
git_dependencies=(
  "${DOTFILES_HOME}/.local/bin/fzf-tab|https://github.com/Aloxaf/fzf-tab.git"
)

install_zshrc=false
install_zprofile=false
install_p10k=false

usage() {
  cat <<'EOF'
Usage: install.sh [zsh] [zprofile] [p10k]

Install the selected Zsh resources. With no component arguments, install all
Zsh resources.
EOF
}

if (( $# == 0 )); then
  install_zshrc=true
  install_zprofile=true
  install_p10k=true
else
  for component in "$@"; do
    case "${component}" in
      zsh) install_zshrc=true ;;
      zprofile) install_zprofile=true ;;
      p10k) install_p10k=true ;;
      --help|-h)
        usage
        exit 0
        ;;
      *)
        usage >&2
        exit 2
        ;;
    esac
  done
fi

initialize_install
zsh_components=()
[[ "${install_zshrc}" != true ]] || zsh_components+=(zsh)
[[ "${install_zprofile}" != true ]] || zsh_components+=(zprofile)
[[ "${install_p10k}" != true ]] || zsh_components+=(p10k)
install_component_dependencies "${zsh_components[@]}"

if [[ "${install_zshrc}" == true ]]; then
  require_source "${component_root}/zshrc"
  install_git_dependencies "${git_dependencies[@]}"
  install_link "${component_root}/zshrc" "${DOTFILES_HOME}/.zshrc" ".zshrc"
fi

if [[ "${install_zprofile}" == true ]]; then
  require_source "${component_root}/zprofile"
  install_link "${component_root}/zprofile" "${DOTFILES_HOME}/.zprofile" ".zprofile"
fi

if [[ "${install_p10k}" == true ]]; then
  require_source "${component_root}/p10k.zsh"
  install_link "${component_root}/p10k.zsh" "${DOTFILES_HOME}/.p10k.zsh" ".p10k.zsh"
fi

p10k_dir="${DOTFILES_HOME}/.powerlevel10k"
p10k_repo="https://github.com/romkatv/powerlevel10k.git"

install_powerlevel10k() {
  local brew_prefix
  local brew_theme

  if [[ -r "${p10k_dir}/powerlevel10k.zsh-theme" ]]; then
    printf 'Powerlevel10k checkout is already present: %s\n' "${p10k_dir}"
    return
  fi

  if [[ "${DOTFILES_PLATFORM}" == macos ]] && command -v brew >/dev/null 2>&1; then
    brew_prefix="$(brew --prefix)"
    brew_theme="${brew_prefix}/share/powerlevel10k/powerlevel10k.zsh-theme"
    if [[ -r "${brew_theme}" ]]; then
      printf 'Powerlevel10k is available through Homebrew: %s\n' "${brew_theme}"
      return
    fi
  fi

  if [[ -e "${p10k_dir}" || -L "${p10k_dir}" ]]; then
    printf 'Existing Powerlevel10k path left unchanged: %s\n' "${p10k_dir}"
    printf 'It does not contain powerlevel10k.zsh-theme.\n'
    return
  fi

  install_git_dependency "${p10k_dir}" "${p10k_repo}" 'Powerlevel10k'
}

if [[ "${install_p10k}" == true ]]; then
  install_powerlevel10k
fi
