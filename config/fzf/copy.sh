#!/usr/bin/env bash
#
# Copy arguments to the system clipboard (or via OSC 52 over SSH/headless).
# Used by fzf's ctrl-y binding. Linked to ~/.config/fzf/copy.sh.

set -euo pipefail

[ "$#" -gt 0 ] || exit 0

IFS=$'\n'
text="$*"

if command -v pbcopy > /dev/null 2>&1; then
  printf '%s' "$text" | pbcopy
elif [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-copy > /dev/null 2>&1; then
  printf '%s' "$text" | wl-copy
elif [ -n "${DISPLAY:-}" ] && command -v xclip > /dev/null 2>&1; then
  printf '%s' "$text" | xclip -selection clipboard
elif [ -n "${DISPLAY:-}" ] && command -v xsel > /dev/null 2>&1; then
  printf '%s' "$text" | xsel --clipboard --input
elif [ -w /dev/tty ]; then
  # OSC 52 fallback for SSH / headless devboxes.
  encoded="$(printf '%s' "$text" | base64 | tr -d '\r\n')"
  printf '\033]52;c;%s\a' "$encoded" > /dev/tty
fi
