#!/usr/bin/env bash
#
# Preview a directory, file, file:line[:col], or image inside fzf's preview pane.
# Linked to ~/.config/fzf/preview.sh.

set -euo pipefail

if [ "$#" -lt 1 ] || [ -z "${1:-}" ]; then
  exit 0
fi

target="${1/#\~\//$HOME/}"
line=0

# Parse file:line or file:line:col specs (e.g. from ripgrep) only when the
# literal path does not exist on disk.
if [ ! -e "$target" ]; then
  # file:line:col first: one pattern with an optional :col lets the greedy
  # file group swallow the line number.
  if { [[ "$target" =~ ^(.+):([0-9]+):[0-9]+$ ]] && [ -e "${BASH_REMATCH[1]}" ]; } \
    || { [[ "$target" =~ ^(.+):([0-9]+)$ ]] && [ -e "${BASH_REMATCH[1]}" ]; }; then
    target="${BASH_REMATCH[1]}"
    line="${BASH_REMATCH[2]}"
  fi
fi

if [ -d "$target" ]; then
  if command -v eza > /dev/null 2>&1; then
    exec eza --tree --level=2 --color=always --group-directories-first -- "$target"
  fi
  exec ls -la -- "$target"
fi

if [ ! -r "$target" ]; then
  printf 'Cannot read: %s\n' "$target"
  exit 0
fi

mime="$(file --brief --dereference --mime -- "$target" 2> /dev/null || true)"

if [[ "$mime" == image/* ]]; then
  dim="${FZF_PREVIEW_COLUMNS:-80}x${FZF_PREVIEW_LINES:-24}"
  if [ -n "${GHOSTTY_RESOURCES_DIR:-}${KITTY_WINDOW_ID:-}" ] && command -v kitten > /dev/null 2>&1; then
    kitten icat --clear --transfer-mode=memory --unicode-placeholder --stdin=no --place="$dim@0x0" "$target" \
      | sed '$d' | sed $'$s/$/\033[m/'
    exit 0
  elif command -v chafa > /dev/null 2>&1; then
    chafa -s "$dim" "$target"
    printf '\n'
    exit 0
  fi
  exec file --brief -- "$target"
fi

if [[ "$mime" == *charset=binary* ]]; then
  exec file --brief -- "$target"
fi

bat_cmd=""
if command -v bat > /dev/null 2>&1; then
  bat_cmd="bat"
elif command -v batcat > /dev/null 2>&1; then
  bat_cmd="batcat"
fi

if [ -n "$bat_cmd" ]; then
  if [ "$line" -gt 0 ]; then
    exec "$bat_cmd" --color=always --style=numbers --pager=never --highlight-line="$line" -- "$target"
  fi
  exec "$bat_cmd" --color=always --style=numbers --pager=never --line-range=:300 -- "$target"
fi

if [ "$line" -gt 0 ]; then
  exec cat -- "$target"
fi
exec head -n 300 -- "$target"
