#!/usr/bin/env bash

set -euo pipefail

projects_dir="${TMUX_PROJECTS_DIR:-$HOME/Developer}"
script_dir="$(cd "$(dirname "$0")" && pwd)"
ansi_reset=$'\033[0m'
# Use the terminal's Zenwritten ANSI palette so the picker follows light/dark mode.
current_color=$'\033[31m'
open_color=$'\033[34m'
detached_color=$'\033[90m'
new_color=$'\033[32m'
current_session=""
if [[ -n "${TMUX:-}" ]]; then
  current_session="$(tmux display-message -p '#S')"
fi

shorten_path() {
  case "$1" in
    "$HOME") printf '~' ;;
    "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
    *) printf '%s' "$1" ;;
  esac
}

project_roots() {
  local seen_roots=''

  emit_root() {
    local directory="$1"
    local root="$directory"

    [[ -d "$directory" ]] || return 0

    if root="$(git -C "$directory" rev-parse --show-toplevel 2>/dev/null)"; then
      directory="$root"
    fi

    case $'\n'"$seen_roots"$'\n' in
      *$'\n'"$directory"$'\n'*) return 0 ;;
    esac

    seen_roots+="$directory"$'\n'
    printf '%s\n' "$directory"
  }

  if command -v zoxide >/dev/null 2>&1; then
    # zoxide query -l is already ordered by frecency. Keep only projects
    # under the configured development directory and emit them immediately.
    while IFS= read -r directory; do
      case "$directory" in
        "$projects_dir"/*) emit_root "$directory" ;;
      esac
    done < <(zoxide query -l 2>/dev/null)
  fi

  if [[ -d "$projects_dir" ]]; then
    for directory in "$projects_dir"/*; do
      [[ -d "$directory" ]] || continue
      emit_root "$directory"
    done
  fi
}

session_entries() {
  sessions="$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)"
  [[ -n "$sessions" ]] || return 0

  while IFS= read -r session; do
    [[ -n "$session" ]] || continue
    # Ignore malformed session names left by older picker versions.
    case "$session" in
      *\\*) continue ;;
    esac
    attached="$(tmux display-message -pt "=$session" '#{session_attached}' 2>/dev/null || printf '0')"
    path="$(tmux list-panes -t "=$session" -F '#{pane_current_path}' 2>/dev/null | sed -n '1p')"
    [[ -n "$path" ]] || path="(path unavailable)"
    display_path="$(shorten_path "$path")"
    if [[ "$session" == "$current_session" ]]; then
      marker='●'
      marker_color="$current_color"
    elif [[ "$attached" -gt 0 ]]; then
      marker='●'
      marker_color="$open_color"
    else
      marker='○'
      marker_color="$detached_color"
    fi
    label="$(printf '%s%s%s  %-28s  %s' "$marker_color" "$marker" "$ansi_reset" "$session" "$display_path")"
    printf '%s\t%s\t%s\tsession\n' "$label" "$session" "$path"
  done <<< "$sessions"
}

project_entries() {
  project_roots | while IFS= read -r path; do
    [[ -n "$path" && -d "$path" ]] || continue
    session="$(basename "$path")"
    if tmux has-session -t "=$session" 2>/dev/null; then
      continue
    fi
    display_path="$(shorten_path "$path")"
    label="$(printf '%s+%s  %-28s  %s' "$new_color" "$ansi_reset" "$session" "$display_path")"
    printf '%s\t%s\t%s\tproject\n' "$label" "$session" "$path"
  done
}

fzf_options=(
  --reverse
  --delimiter=$'\t'
  --with-nth=1
  --nth=1
  --no-multi
  --bind=ctrl-k:kill-line
  --ansi
  --margin=1
  --prompt='Project> '
  --query="${1:-}"
)

if [[ -n "${TMUX:-}" ]]; then
  fzf_options+=(--height=100% --border=rounded)
else
  fzf_options+=(--height=40% --border=none)
fi

menu="$(
  {
    session_entries
    project_entries
  } | "$script_dir/tmux-fzf.sh" "${fzf_options[@]}" || true
)"

[[ -n "$menu" ]] || exit 0

IFS=$'\t' read -r _label session path type <<< "$menu"

if [[ "$type" == "session" ]]; then
  if [[ -n "${TMUX:-}" ]]; then
    tmux switch-client -t "=$session"
  else
    tmux attach-session -t "=$session"
  fi
elif [[ -n "${TMUX:-}" ]]; then
  tmux new-session -d -s "$session" -c "$path"
  tmux switch-client -t "=$session"
else
  tmux new-session -s "$session" -c "$path"
fi
