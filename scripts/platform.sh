# Platform detection and package adapters. os-release is read as data.

detect_platform() {
  local release_file="${1:-/etc/os-release}" id= line
  case "$(uname -s)" in
    Darwin) DOTFILES_PLATFORM=macos; DOTFILES_PACKAGE_MANAGER=brew ;;
    Linux)
      if [[ -r "${release_file}" ]]; then
        while IFS= read -r line || [[ -n "${line}" ]]; do
          if [[ "${line}" == ID=* ]]; then
            id="${line#ID=}"
            case "${id}" in
              \"*\") id="${id:1:${#id}-2}" ;;
              \'*\') id="${id:1:${#id}-2}" ;;
            esac
            break
          fi
        done < "${release_file}"
      fi
      case "${id}" in
        fedora) DOTFILES_PLATFORM=fedora; DOTFILES_PACKAGE_MANAGER=dnf ;;
        arch) DOTFILES_PLATFORM=arch; DOTFILES_PACKAGE_MANAGER=pacman ;;
        *) printf 'Error: unsupported Linux distribution (ID=%s); use Fedora or Arch.\n' "${id:-unknown}" >&2; return 1 ;;
      esac
      ;;
    *) printf 'Error: unsupported operating system; use macOS, Fedora or Arch.\n' >&2; return 1 ;;
  esac
}

# Prefer working tools on PATH, but let fresh installs find user-local binaries
# and Homebrew without requiring a login-shell restart.
prepare_install_path() {
  local prefix
  case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *) export PATH="${PATH}:${HOME}/.local/bin" ;;
  esac
  if [[ "${DOTFILES_PLATFORM}" == macos ]] && ! command -v brew >/dev/null 2>&1; then
    for prefix in /opt/homebrew /usr/local; do
      if [[ -x "${prefix}/bin/brew" ]]; then
        export PATH="${PATH}:${prefix}/bin"
        break
      fi
    done
  fi
}

install_platform_packages() {
  local manager="${DOTFILES_PACKAGE_MANAGER}" package
  local args=() privilege=()
  (( $# > 0 )) || return 0
  if ! command -v "${manager}" >/dev/null 2>&1; then
    printf 'Error: %s is required to install: %s\n' "${manager}" "$*" >&2
    return 1
  fi
  if [[ "${manager}" != brew && "${EUID}" != 0 ]]; then
    if [[ "${DOTFILES_INSTALL_YES:-false}" == true ]]; then
      privilege=(sudo -n)
    else
      privilege=(sudo)
    fi
  fi
  case "${manager}" in
    brew)
      for package in "$@"; do
        brew install "${package}"
      done
      ;;
    dnf)
      [[ "${DOTFILES_INSTALL_YES:-false}" != true ]] || args+=(-y)
      "${privilege[@]+"${privilege[@]}"}" dnf install "${args[@]+"${args[@]}"}" "$@"
      ;;
    pacman)
      [[ "${DOTFILES_INSTALL_YES:-false}" != true ]] || args+=(--noconfirm)
      # Do not refresh databases without a full upgrade on Arch.
      "${privilege[@]+"${privilege[@]}"}" pacman -S --needed "${args[@]+"${args[@]}"}" "$@"
      ;;
  esac
}
