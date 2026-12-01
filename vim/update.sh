#!/usr/bin/env bash
set -euo pipefail

vim_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd -- "${vim_root}/.." && pwd)"
source "${DOTFILES_ROOT}/scripts/common.sh"
lock_file="${vim_root}/plugins.lock"
plugin_root="${DOTFILES_HOME}/.vim/pack/plugins/start"
clean_requested=false

if (( $# > 1 )); then
  printf 'Usage: %s [--clean]\n' "${BASH_SOURCE[0]##*/}" >&2
  exit 2
fi

case "${1:-}" in
  '') ;;
  --clean) clean_requested=true ;;
  --help|-h)
    printf 'Usage: %s [--clean]\n' "${BASH_SOURCE[0]##*/}"
    printf '%s\n' 'By default, dirty Git checkouts are preserved and skipped.'
    printf '%s\n' 'With --clean, managed Vim plugin checkouts are reset and cleaned before updating.'
    exit 0
    ;;
  *)
    printf 'Usage: %s [--clean]\n' "${BASH_SOURCE[0]##*/}" >&2
    exit 2
    ;;
esac

if [[ ! -f "${lock_file}" ]]; then
  printf 'Error: Vim plugin lockfile not found at %s\n' "${lock_file}" >&2
  exit 1
fi

if ! is_managed_link "${vim_root}/vimrc" "${DOTFILES_HOME}/.vimrc" || [[ ! -d "${plugin_root}" ]]; then
  printf '%s\n' 'Skipping Vim plugins: managed Vim config or plugin directory is missing' >&2
  exit 0
fi

printf '%s\n' 'Updating Vim plugins...'
temporary_lock="$(mktemp "${lock_file}.XXXXXXXX")"
trap 'rm -f "${temporary_lock}"' EXIT

while IFS= read -r line; do
  if [[ -z "${line}" || "${line:0:1}" == "#" ]]; then
    printf '%s\n' "${line}" >> "${temporary_lock}"
    continue
  fi

  IFS='|' read -r name repository locked_commit <<< "${line}"

  plugin_path="${plugin_root}/${name}"
  if [[ ! -d "${plugin_path}" ]]; then
    printf 'Skipping %s: plugin directory is missing; run install.sh first\n' "${name}"
    printf '%s|%s|%s\n' "${name}" "${repository}" "${locked_commit}" >> "${temporary_lock}"
    continue
  fi

  if [[ ! -e "${plugin_path}/.git" ]] || ! git -C "${plugin_path}" rev-parse --git-dir >/dev/null 2>&1; then
    printf 'Skipping %s: existing directory is not a Git checkout\n' "${name}"
    printf '%s|%s|%s\n' "${name}" "${repository}" "${locked_commit}" >> "${temporary_lock}"
    continue
  fi

  if [[ "${clean_requested}" == true ]]; then
    printf 'Cleaning %s\n' "${name}"
    git -C "${plugin_path}" reset --hard HEAD
    git -C "${plugin_path}" clean -fd
    git -C "${plugin_path}" submodule sync --recursive
    git -C "${plugin_path}" submodule deinit -f --all >/dev/null 2>&1 || true
    git -C "${plugin_path}" submodule update --init --recursive
  fi

  if [[ -n "$(git -C "${plugin_path}" status --porcelain)" ]]; then
    printf 'Skipping %s: working tree has local changes\n' "${name}"
    printf '%s|%s|%s\n' "${name}" "${repository}" "${locked_commit}" >> "${temporary_lock}"
    continue
  fi

  printf 'Fetching %s\n' "${name}"
  git -C "${plugin_path}" fetch --prune origin
  git -C "${plugin_path}" remote set-head origin -a >/dev/null 2>&1 || true

  default_ref="$(git -C "${plugin_path}" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [[ -z "${default_ref}" ]]; then
    current_branch="$(git -C "${plugin_path}" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
    if [[ -n "${current_branch}" ]] && git -C "${plugin_path}" show-ref --verify --quiet "refs/remotes/origin/${current_branch}"; then
      default_ref="origin/${current_branch}"
    fi
  fi

  if [[ -z "${default_ref}" ]]; then
    printf 'Skipping %s: could not determine the default branch\n' "${name}"
    printf '%s|%s|%s\n' "${name}" "${repository}" "${locked_commit}" >> "${temporary_lock}"
    continue
  fi

  new_commit="$(git -C "${plugin_path}" rev-parse "${default_ref}")"
  if [[ "${new_commit}" == "${locked_commit}" ]]; then
    printf '%s is already current (%s)\n' "${name}" "${locked_commit}"
  else
    printf 'Updating %s: %s -> %s\n' "${name}" "${locked_commit}" "${new_commit}"
    git -C "${plugin_path}" checkout --detach "${new_commit}"
  fi

  printf '%s|%s|%s\n' "${name}" "${repository}" "${new_commit}" >> "${temporary_lock}"
done < "${lock_file}"

if ! cmp -s "${temporary_lock}" "${lock_file}"; then
  # Tracked lockfile is a regular, non-executable file.
  chmod 644 "${temporary_lock}"
  mv "${temporary_lock}" "${lock_file}"
  printf 'Vim plugin lockfile updated: %s\n' "${lock_file}"
fi
