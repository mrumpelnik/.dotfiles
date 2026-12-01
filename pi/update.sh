#!/usr/bin/env bash
set -euo pipefail

if (( $# > 1 )); then
  printf 'Usage: %s [--clean]\n' "${BASH_SOURCE[0]##*/}" >&2
  exit 2
fi

case "${1:-}" in
  ''|--clean) ;;
  --help|-h)
    printf 'Usage: %s [--clean]\n' "${BASH_SOURCE[0]##*/}"
    printf '%s\n' 'Update Pi and its configured packages.'
    exit 0
    ;;
  *)
    printf 'Usage: %s [--clean]\n' "${BASH_SOURCE[0]##*/}" >&2
    exit 2
    ;;
esac

component_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${component_root}/.." && pwd)"
source "${DOTFILES_ROOT}/scripts/common.sh"
source "${component_root}/paths.sh"
initialize_install

if ! is_managed_link "${component_root}/settings.json" "${pi_agent_dir}/settings.json"; then
  printf '%s\n' 'Skipping Pi: managed settings are not installed' >&2
  exit 0
fi
if ! command -v pi >/dev/null 2>&1; then
  printf '%s\n' 'Skipping Pi: pi is not installed' >&2
  exit 0
fi
if ! dependency_ready node; then
  printf '%s\n' 'Skipping Pi: Node.js >= 22.19 and npm are required; run pi/install.sh' >&2
  exit 0
fi

printf '%s\n' 'Updating Pi and its packages to the newest releases...'
pi update --all
