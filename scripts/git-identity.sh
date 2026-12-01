# Collect identity before root installation mutates anything; never prompt in --yes mode.
collect_git_identity() {
  local local_config="${DOTFILES_HOME}/.gitconfig.local"
  if [[ -e "${local_config}" || -L "${local_config}" ]]; then
    if [[ -f "${local_config}" && -r "${local_config}" ]]; then return 0; fi
    printf 'Error: expected a readable Git config at %s.\n' "${local_config}" >&2
    return 1
  fi

  DOTFILES_GIT_NAME="${DOTFILES_GIT_NAME:-$(git config --global --includes --get user.name 2>/dev/null || true)}"
  DOTFILES_GIT_EMAIL="${DOTFILES_GIT_EMAIL:-$(git config --global --includes --get user.email 2>/dev/null || true)}"
  if [[ "${DOTFILES_INSTALL_YES:-false}" != true && -t 0 && -t 2 ]]; then
    if [[ -z "${DOTFILES_GIT_NAME//[[:space:]]/}" ]]; then
      read -r -p 'Git user name: ' DOTFILES_GIT_NAME || return 1
    fi
    if [[ -z "${DOTFILES_GIT_EMAIL//[[:space:]]/}" ]]; then
      read -r -p 'Git user email: ' DOTFILES_GIT_EMAIL || return 1
    fi
  fi
  if [[ -z "${DOTFILES_GIT_NAME//[[:space:]]/}" || -z "${DOTFILES_GIT_EMAIL//[[:space:]]/}" ]]; then
    printf 'Error: set DOTFILES_GIT_NAME and DOTFILES_GIT_EMAIL, or configure an existing global Git identity.\n' >&2
    return 1
  fi
  export DOTFILES_GIT_NAME DOTFILES_GIT_EMAIL
}

write_git_identity() (
  local target="${DOTFILES_HOME}/.gitconfig.local" temporary
  if [[ -e "${target}" || -L "${target}" ]]; then return 0; fi
  umask 077
  temporary="$(mktemp "${target}.XXXXXXXX")"
  trap 'rm -f -- "${temporary}"' EXIT
  git config --file "${temporary}" user.name "${DOTFILES_GIT_NAME}"
  git config --file "${temporary}" user.email "${DOTFILES_GIT_EMAIL}"
  mv -n -- "${temporary}" "${target}"
  printf 'Machine-local Git identity: %s\n' "${target}"
)
