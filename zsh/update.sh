#!/usr/bin/env bash
set -euo pipefail

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
# shellcheck source=../scripts/common.sh
source "${DOTFILES_ROOT}/scripts/common.sh"

fzf_tab_dir="${DOTFILES_HOME}/.local/bin/fzf-tab"
p10k_dir="${DOTFILES_HOME}/.powerlevel10k"
clean_requested=false

usage() {
  cat <<'EOF'
Usage: update.sh [--clean]

Update fzf-tab and Powerlevel10k.

By default, dirty Git checkouts are preserved and skipped. With --clean,
managed checkouts are cleaned or reinstalled before they are updated.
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

if is_managed_link "${component_root}/zshrc" "${DOTFILES_HOME}/.zshrc"; then
  update_git_checkout 'fzf-tab' "${fzf_tab_dir}" "${clean_requested}"
else
  printf '%s\n' 'Skipping fzf-tab: managed zshrc is not installed'
fi

if is_managed_link "${component_root}/p10k.zsh" "${DOTFILES_HOME}/.p10k.zsh"; then
  update_git_checkout 'Powerlevel10k' "${p10k_dir}" "${clean_requested}"
else
  printf '%s\n' 'Skipping Powerlevel10k: managed p10k config is not installed'
fi
