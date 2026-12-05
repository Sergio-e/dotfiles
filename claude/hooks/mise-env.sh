#!/bin/bash
#
# Claude Code hook for SessionStart and CwdChanged: gives later Bash commands
# mise's environment for the session's directory (runtimes and the project's
# [env], such as GH_CONFIG_DIR) through $CLAUDE_ENV_FILE. Claude Code clears
# that file on each CwdChanged, so the newest directory always wins.

[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
[ -x /opt/homebrew/bin/mise ] || exit 0

dir="$(/usr/bin/jq -r '.new_cwd // .cwd // empty' 2> /dev/null)"
if [ -n "$dir" ]; then
  cd "$dir" 2> /dev/null || exit 0
fi

# Claude started from an app gets only the system PATH: add Homebrew's, which
# mise keeps behind the checkout's runtimes.
command -v brew > /dev/null || eval "$(/opt/homebrew/bin/brew shellenv)"

/opt/homebrew/bin/mise hook-env --shell bash --force >> "$CLAUDE_ENV_FILE"
