#!/usr/bin/env bash

script_dir="$(cd "$(dirname "$0")" && pwd)"

# Search and switch between running sessions, or create a new one.
new_session_label='+  New session'
developer_icon=''
terminal_icon=''
developer_root="$HOME/Developer"
current_path="$(tmux display-message -p '#{pane_current_path}')"
session_entries=()

while IFS= read -r session_name; do
  [[ -n "$session_name" ]] || continue

  session_path="$(tmux list-panes -t "=$session_name" -F '#{pane_current_path}' \
    | sed -n '1p')"
  icon="$terminal_icon"
  case "$session_path" in
    "$developer_root"|"$developer_root"/*)
      icon="$developer_icon"
      ;;
  esac
  session_entries+=("$icon  $session_name")
done < <(tmux list-sessions -F '#{session_last_attached} #{session_name}' \
  | sort -rn \
  | sed -E 's/^[0-9]+ //')

selection="$(printf '%s\n' "$new_session_label" "${session_entries[@]}" \
  | "$script_dir/tmux-fzf.sh" --reverse --margin=1 --border=rounded --bind='ctrl-k:kill-line' --prompt='Session> ' || true)"

case "$selection" in
  "$new_session_label")
    read -r -p 'New session name: ' session_name || true
    if [[ -z "$session_name" ]]; then
      session_name='Main'
    fi

    if tmux has-session -t "=$session_name" 2>/dev/null; then
      tmux switch-client -t "=$session_name"
    else
      tmux new-session -d -s "$session_name" -c "$current_path"
      tmux switch-client -t "=$session_name"
    fi
    ;;
  '')
    ;;
  *)
    target_session="${selection#*  }"
    tmux switch-client -t "=$target_session"
    ;;
esac
