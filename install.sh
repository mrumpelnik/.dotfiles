#!/usr/bin/env bash
set -euo pipefail

DOTFILES_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "${DOTFILES_ROOT}/scripts/common.sh"
source "${DOTFILES_ROOT}/scripts/git-identity.sh"

components=(nvim zsh zprofile p10k home vim tmux workmux lig ghostty pi wezterm)
selected=()
local_config="${DOTFILES_ROOT}/.install.local.conf"
config=
dry_run=false
yes=false
interactive=false

usage() {
  printf '%s\n' 'Usage: ./install.sh [--config FILE] [--yes] [--dry-run]' \
    'Use the numbered checklist, or select components with a plain-text config.' \
    '--yes needs an explicit or saved config to apply; --dry-run changes nothing.'
}

usage_error() {
  printf 'Error: %s\n' "$1" >&2
  usage >&2
  exit 2
}

while (( $# > 0 )); do
  case "$1" in
    --config)
      [[ $# -ge 2 && -n "$2" && "$2" != --* && -z "${config}" ]] || usage_error '--config needs one file path.'
      config="$2"
      shift
      ;;
    --yes) yes=true ;;
    --dry-run) dry_run=true ;;
    --help|-h) usage; exit 0 ;;
    *) usage_error "unknown option: $1" ;;
  esac
  shift
done

initialize_install
if [[ -t 0 && -t 1 && -t 2 ]]; then interactive=true; fi
if [[ "${dry_run}" == false && "${yes}" == false && "${interactive}" == false ]]; then
  usage_error 'no terminal; use --config FILE --yes (or --dry-run).'
fi

is_selected() {
  local component
  for component in ${selected[@]+"${selected[@]}"}; do
    [[ "${component}" != "$1" ]] || return 0
  done
  return 1
}

load_config() {
  local line component recognized
  [[ -f "$1" && -r "$1" ]] || usage_error "cannot read config: $1"
  while IFS= read -r line || [[ -n "${line}" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -n "${line}" && "${line}" != \#* ]] || continue
    recognized=false
    for component in "${components[@]}"; do
      [[ "${component}" != "${line}" ]] || recognized=true
    done
    [[ "${recognized}" == true ]] || usage_error "invalid component in $1: ${line}"
    ! is_selected "${line}" || usage_error "duplicate component in $1: ${line}"
    selected+=("${line}")
  done < "$1"
  ((${#selected[@]} > 0)) || usage_error "no components in $1"
}

pick_components() {
  local i mark input number answer invalid
  local choices=()
  printf 'Select configuration components (Workmux and Lig are optional):\n'
  for ((i = 0; i < ${#components[@]}; i++)); do
    mark=' '
    if is_selected "${components[i]}"; then mark=x; fi
    printf '  %2d. [%s] %s\n' "$((i + 1))" "${mark}" "${components[i]}"
  done
  while true; do
    choices=()
    read -r -p 'Enter numbers separated by spaces, Enter for defaults, or q to quit: ' input || exit 1
    read -r -a choices <<< "${input}"
    [[ -n "${choices[0]-}" ]] || return 0
    [[ "${input}" != q ]] || exit 0
    invalid=false
    answer=' '
    for number in "${choices[@]}"; do
      if [[ ! "${number}" =~ ^[1-9][0-9]?$ || "${answer}" == *" ${number} "* ]] || (( number > ${#components[@]} )); then
        invalid=true
        break
      fi
      answer+="${number} "
    done
    if [[ "${invalid}" == true ]]; then
      printf 'Enter unique numbers from 1 to %d.\n' "${#components[@]}" >&2
      continue
    fi
    selected=()
    for number in "${choices[@]}"; do
      selected+=("${components[number - 1]}")
    done
    return 0
  done
}

save_selection() (
  local temporary
  umask 077
  temporary="$(mktemp "${local_config}.XXXXXXXX")"
  trap 'rm -f -- "${temporary}"' EXIT
  printf '%s\n' "${ordered[@]}" > "${temporary}"
  mv -f -- "${temporary}" "${local_config}"
  printf 'Saved selection to %s\n' "${local_config}"
)

if [[ -n "${config}" ]]; then
  load_config "${config}"
elif [[ -e "${local_config}" || -L "${local_config}" ]]; then
  load_config "${local_config}"
elif [[ "${yes}" == true && "${dry_run}" == false ]]; then
  usage_error '--yes needs --config FILE or a saved .install.local.conf.'
else
  for component in "${components[@]}"; do
    case "${component}" in workmux|lig) ;; *) selected+=("${component}") ;; esac
  done
fi

use_picker=false
if [[ "${interactive}" == true && "${yes}" == false && "${dry_run}" == false && -z "${config}" ]]; then
  use_picker=true
  pick_components
fi

ordered=()
for component in "${components[@]}"; do
  if is_selected "${component}"; then ordered+=("${component}"); fi
done
printf 'Platform: %s\n\nConfiguration components:\n' "${DOTFILES_PLATFORM}"
printf '  %s\n' "${ordered[@]}"
show_dependencies "${ordered[@]}"
show_install_notes "${ordered[@]}"

if [[ "${dry_run}" == true ]]; then
  printf '\nDry run: no files or packages changed.\n'
  exit 0
fi

if [[ "${yes}" == false ]]; then
  read -r -p 'Apply this plan? [y/N] ' reply
  [[ "${reply}" == [yY] || "${reply}" == [yY][eE][sS] ]] || exit 0
fi

export DOTFILES_INSTALL_YES="${yes}"
if [[ "${yes}" == true ]]; then export GIT_TERMINAL_PROMPT=0; fi
# Existing Git identity must be read before the home component replaces ~/.gitconfig.
if is_selected home; then collect_git_identity; fi
install_component_dependencies "${ordered[@]}"

zsh_components=()
for component in zsh zprofile p10k; do
  if is_selected "${component}"; then zsh_components+=("${component}"); fi
done
for component in "${ordered[@]}"; do
  case "${component}" in
    zsh|zprofile|p10k)
      if [[ -n "${zsh_components[0]-}" ]]; then
        "${DOTFILES_ROOT}/zsh/install.sh" "${zsh_components[@]}"
        zsh_components=()
      fi
      ;;
    *) "${DOTFILES_ROOT}/${component}/install.sh" ;;
  esac
done

if [[ "${use_picker}" == true ]]; then
  if read -r -p 'Save these as defaults for next time? [y/N] ' reply &&
    [[ "${reply}" == [yY] || "${reply}" == [yY][eE][sS] ]]; then
    save_selection
  fi
fi
