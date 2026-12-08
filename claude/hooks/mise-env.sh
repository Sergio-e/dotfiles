#!/bin/bash
#
# Claude Code hook for SessionStart and CwdChanged: gives later Bash commands
# mise's environment for the session's directory (runtimes and the project's
# [env], such as GH_CONFIG_DIR) through $CLAUDE_ENV_FILE. Claude Code clears
# that file on each CwdChanged, so the newest directory always wins.

[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0

# Claude started from a macOS app gets only the system PATH: add Homebrew's,
# which mise keeps behind the checkout's runtimes.
if [ -x /opt/homebrew/bin/brew ] && ! command -v brew > /dev/null; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi
[[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$PATH:$HOME/.local/bin"

mise_bin="$(command -v mise 2> /dev/null || true)"
[ -n "$mise_bin" ] || exit 0

jq_bin="$(command -v jq 2> /dev/null || true)"
if [ -n "$jq_bin" ]; then
  dir="$("$jq_bin" -r '.new_cwd // .cwd // empty' 2> /dev/null)"
  if [ -n "$dir" ]; then
    cd "$dir" 2> /dev/null || exit 0
  fi
fi

"$mise_bin" hook-env --shell bash --force >> "$CLAUDE_ENV_FILE"
