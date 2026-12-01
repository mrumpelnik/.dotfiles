#!/usr/bin/env bash
# Desktop actions for tmux; headless sessions keep tmux's own buffer and theme.
set -euo pipefail

os="$(uname -s)"
case "${1:-}" in
  dark)
    case "${os}" in
      Darwin) [[ "$(defaults read -g AppleInterfaceStyle 2>/dev/null || true)" == Dark ]] ;;
      Linux)
        appearance=
        if command -v gdbus >/dev/null 2>&1; then
          appearance="$(gdbus call --session --timeout 1 \
            --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop \
            --method org.freedesktop.portal.Settings.Read org.freedesktop.appearance color-scheme 2>/dev/null || true)"
        fi
        case "${appearance}" in
          *'uint32 1'*) exit 0 ;;
          *'uint32 2'*) exit 1 ;;
        esac
        command -v gsettings >/dev/null 2>&1 &&
          [[ "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || true)" == "'prefer-dark'" ]]
        ;;
      *) exit 1 ;;
    esac
    ;;
  copy)
    if [[ "${os}" == Darwin ]] && command -v pbcopy >/dev/null 2>&1; then
      exec pbcopy
    elif [[ "${os}" == Linux ]]; then
      if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v wl-copy >/dev/null 2>&1; then
        exec wl-copy
      elif [[ -n "${DISPLAY:-}" ]] && command -v xclip >/dev/null 2>&1; then
        exec xclip -in -selection clipboard >/dev/null 2>&1
      fi
    fi
    exec cat >/dev/null
    ;;
  open)
    # The picker supplies only absolute paths and HTTP(S) URLs.
    case "${2:-}" in /*|http://*|https://*) ;; *) exit 1 ;; esac
    case "${os}" in
      Darwin) exec open "$2" ;;
      Linux) exec xdg-open "$2" ;;
      *) exit 1 ;;
    esac
    ;;
  *) exit 2 ;;
esac
