#!/usr/bin/env bash
set -euo pipefail

dotfiles_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
clean_requested=false

usage() {
  cat <<'EOF'
Usage: update.sh [--clean]

Update Neovim, Vim, fzf-tab, Powerlevel10k, and Pi.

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

run_component_update() {
  local component="$1"
  local script="${dotfiles_root}/${component}/update.sh"

  if [[ ! -x "${script}" ]]; then
    printf 'Error: update script not found or not executable: %s\n' "${script}" >&2
    return 1
  fi

  if [[ "${clean_requested}" == true ]]; then
    "${script}" --clean
  else
    "${script}"
  fi
}

# Only components with update behavior need an update script. Components such
# as home, tmux, workmux, and Ghostty are installed by their own scripts but
# have nothing to update.
run_component_update pi
run_component_update nvim
run_component_update vim
run_component_update zsh
