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

if ! command -v pi >/dev/null 2>&1; then
  printf '%s\n' 'Skipping Pi: pi is not installed' >&2
  exit 0
fi

printf '%s\n' 'Updating Pi and its packages to the newest releases...'
pi update --all
