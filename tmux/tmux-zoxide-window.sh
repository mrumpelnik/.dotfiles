#!/usr/bin/env bash

script_dir="$(cd "$(dirname "$0")" && pwd)"

# Open a zoxide-ranked directory in a new tmux window.
directory="$(zoxide query -l | "$script_dir/tmux-fzf.sh" --reverse --prompt='Directory> ' || true)"

if [[ -n "$directory" ]]; then
  tmux new-window -c "$directory" -n "$(basename "$directory")"
fi
