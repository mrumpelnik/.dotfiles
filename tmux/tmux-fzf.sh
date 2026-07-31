#!/usr/bin/env bash

# Apply the active tmux theme first, then preserve user defaults as overrides.
# fzf command-line options supplied by each picker still take final precedence.
if [[ -n "${TMUX_FZF_THEME_OPTS:-}" ]]; then
  export FZF_DEFAULT_OPTS="${TMUX_FZF_THEME_OPTS}${FZF_DEFAULT_OPTS:+ ${FZF_DEFAULT_OPTS}}"
fi

exec fzf "$@"
