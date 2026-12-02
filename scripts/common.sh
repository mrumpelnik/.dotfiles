# Shared helpers for component installation, dependency setup, and Git checkout updates.

if [[ -z "${DOTFILES_ROOT:-}" ]]; then
  DOTFILES_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fi

DOTFILES_HOME="${HOME:?HOME is not set}"
DOTFILES_OLD_ROOT="${DOTFILES_ROOT}/old"

source "${DOTFILES_ROOT}/scripts/platform.sh"
source "${DOTFILES_ROOT}/scripts/dependencies.sh"
source "${DOTFILES_ROOT}/scripts/releases.sh"

initialize_install() {
  detect_platform || return
  prepare_install_path
}

show_install_notes() {
  local component
  for component in "$@"; do
    case "${component}" in
      ghostty|wezterm)
        local app
        case "${component}" in ghostty) app=Ghostty ;; wezterm) app=WezTerm ;; esac
        if ! command -v "${component}" >/dev/null 2>&1 &&
          { [[ "${DOTFILES_PLATFORM}" != macos ]] || [[ ! -d "/Applications/${app}.app" && ! -d "${HOME}/Applications/${app}.app" ]]; }; then
          printf 'Note: %s app not detected; only its configuration will be installed.\n' "${app}"
        fi
        if command -v fc-list >/dev/null 2>&1; then
          if ! fc-list : family | grep -i -Fx 'CommitMono Nerd Font' >/dev/null; then
            printf '%s\n' 'Note: CommitMono Nerd Font not found by fontconfig; install the font separately.'
          fi
        else
          printf '%s\n' 'Note: could not check CommitMono Nerd Font (fc-list unavailable); verify it separately.'
        fi
        ;;
      pi)
        if [[ "${DOTFILES_PLATFORM}" != macos ]]; then
          printf '%s\n' 'Note: persistent Pi MCP OAuth needs an unlocked Secret Service keyring; headless sign-in alone does not provide one.'
          if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && ! -S "${XDG_RUNTIME_DIR:-/run/user/${EUID}}/bus" ]]; then
            printf '%s\n' 'Note: no session D-Bus detected; desktop keyring and display inhibition may be unavailable.'
          fi
          if ! command -v systemd-inhibit >/dev/null 2>&1 && ! command -v caffeinate >/dev/null 2>&1; then
            printf '%s\n' 'Note: no systemd-inhibit or caffeinate found; Pi sleep inhibition may be unavailable.'
          fi
          printf '%s\n' 'Note: Pi display inhibition also needs a desktop ScreenSaver D-Bus service.'
        fi
        ;;
      vim)
        if [[ "${DOTFILES_PLATFORM}" != macos ]]; then
          printf '%s\n' 'Note: Vim appearance detection needs a running desktop portal with a Settings backend.'
        fi
        ;;
    esac
  done
}

install_git_dependency() {
  local path="$1"
  local repository="$2"
  local label="${3:-Git dependency}"

  if [[ -d "${path}/.git" ]]; then
    printf '%s is already present: %s\n' "${label}" "${path}"
    return
  fi

  if [[ -e "${path}" || -L "${path}" ]]; then
    printf 'Existing %s left unchanged: %s\n' "${label}" "${path}"
    return
  fi

  printf 'Installing %s from %s at %s\n' "${label}" "${repository}" "${path}"
  mkdir -p "$(dirname -- "${path}")"
  git clone --depth=1 "${repository}" "${path}"
}

install_git_dependencies() {
  local dependency
  local path
  local repository

  for dependency in "$@"; do
    IFS='|' read -r path repository <<< "${dependency}"
    if [[ -z "${path}" || -z "${repository}" ]]; then
      printf 'Error: invalid Git dependency specification: %s\n' "${dependency}" >&2
      return 1
    fi
    install_git_dependency "${path}" "${repository}"
  done
}

require_source() {
  local source="$1"

  if [[ ! -e "${source}" && ! -L "${source}" ]]; then
    printf 'Error: required dotfile not found at %s\n' "${source}" >&2
    return 1
  fi
}

backup_existing() {
  local target="$1"
  local label="$2"
  local stamp
  local backup_path
  local backup_index

  mkdir -p "${DOTFILES_OLD_ROOT}"
  stamp="$(date +%Y%m%d-%H%M%S)"
  backup_path="${DOTFILES_OLD_ROOT}/${label}-${stamp}"
  backup_index=1

  while [[ -e "${backup_path}" || -L "${backup_path}" ]]; do
    backup_path="${DOTFILES_OLD_ROOT}/${label}-${stamp}-${backup_index}"
    backup_index=$((backup_index + 1))
  done

  printf 'Existing %s found at %s\n' "${label}" "${target}"
  printf 'Moving it to %s\n' "${backup_path}"
  mv "${target}" "${backup_path}"
}

is_managed_link() {
  [[ -L "$2" && "$(readlink "$2")" == "$1" ]]
}

install_link() {
  local source="$1"
  local target="$2"
  local label="$3"

  if is_managed_link "${source}" "${target}"; then
    printf '%s symlink is already correct: %s -> %s\n' "${label}" "${target}" "${source}"
    return
  fi

  if [[ -e "${target}" || -L "${target}" ]]; then
    backup_existing "${target}" "${label}"
  else
    printf 'No existing %s found at %s\n' "${label}" "${target}"
  fi

  ln -s "${source}" "${target}"
  printf 'Installed %s: %s -> %s\n' "${label}" "${target}" "${source}"
}

update_git_checkout() {
  local label="$1"
  local checkout_path="$2"
  local clean_requested="$3"
  local default_ref
  local current_branch
  local current_commit
  local new_commit

  if [[ ! -e "${checkout_path}" && ! -L "${checkout_path}" ]]; then
    printf 'Skipping %s: checkout is missing\n' "${label}"
    return
  fi

  if [[ ! -e "${checkout_path}/.git" ]] || ! git -C "${checkout_path}" rev-parse --git-dir >/dev/null 2>&1; then
    printf 'Skipping %s: existing path is not a Git checkout\n' "${label}"
    return
  fi

  if [[ "${clean_requested}" == true ]]; then
    printf 'Cleaning %s\n' "${label}"
    git -C "${checkout_path}" reset --hard HEAD
    git -C "${checkout_path}" clean -fd
    git -C "${checkout_path}" submodule sync --recursive
    git -C "${checkout_path}" submodule deinit -f --all >/dev/null 2>&1 || true
    git -C "${checkout_path}" submodule update --init --recursive
  fi

  if [[ -n "$(git -C "${checkout_path}" status --porcelain)" ]]; then
    printf 'Skipping %s: working tree has local changes\n' "${label}"
    return
  fi

  printf 'Fetching %s\n' "${label}"
  git -C "${checkout_path}" fetch --prune origin
  git -C "${checkout_path}" remote set-head origin -a >/dev/null 2>&1 || true

  default_ref="$(git -C "${checkout_path}" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [[ -z "${default_ref}" ]]; then
    current_branch="$(git -C "${checkout_path}" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
    if [[ -n "${current_branch}" ]] && git -C "${checkout_path}" show-ref --verify --quiet "refs/remotes/origin/${current_branch}"; then
      default_ref="origin/${current_branch}"
    fi
  fi

  if [[ -z "${default_ref}" ]]; then
    printf 'Skipping %s: could not determine the default branch\n' "${label}"
    return
  fi

  current_commit="$(git -C "${checkout_path}" rev-parse HEAD)"
  new_commit="$(git -C "${checkout_path}" rev-parse "${default_ref}")"
  if [[ "${new_commit}" == "${current_commit}" ]]; then
    printf '%s is already current (%s)\n' "${label}" "${current_commit}"
    return
  fi

  printf 'Updating %s: %s -> %s\n' "${label}" "${current_commit}" "${new_commit}"
  current_branch="$(git -C "${checkout_path}" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
  if [[ -n "${current_branch}" ]]; then
    git -C "${checkout_path}" merge --ff-only "${new_commit}"
  else
    git -C "${checkout_path}" checkout --detach "${new_commit}"
  fi
}
