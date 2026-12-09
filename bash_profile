# macOS login shell. Sets macOS-specific environment, then sources ~/.bashrc
# (which holds shared non-interactive settings above its interactive guard and
# prompt, completion, history and key bindings below it).

# Docker Desktop CLI tools
[[ ":$PATH:" == *":$HOME/.docker/bin:"* ]] || export PATH="$PATH:$HOME/.docker/bin"

# macOS hands us LC_CTYPE=UTF-8 but leaves LANG empty, so every other LC_*
# category has nothing to fall back to. bash-completion warns about
# LC_COLLATE on that. Set it before anything sources completions below.
export LANG="${LANG:-en_US.UTF-8}"

# Set PATH, MANPATH, etc., for Homebrew. Homebrew's own settings live in
# ~/.homebrew/brew.env (homebrew/brew.env), which every brew command reads.
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"

# Keg-only PostgreSQL 19 (psql, pg_config)
if [ -d /opt/homebrew/opt/postgresql@19/bin ] && [[ ":$PATH:" != *":/opt/homebrew/opt/postgresql@19/bin:"* ]]; then
  export PATH="/opt/homebrew/opt/postgresql@19/bin:$PATH"
fi

# Load shared non-interactive and interactive shell configuration.
if [ -r "$HOME/.bashrc" ]; then
  # shellcheck source=/dev/null
  source "$HOME/.bashrc"
else
  _bp_src="${BASH_SOURCE[0]}"
  while [ -L "$_bp_src" ]; do
    _bp_link="$(readlink "$_bp_src")"
    if [[ "$_bp_link" == /* ]]; then
      _bp_src="$_bp_link"
    else
      _bp_src="${_bp_src%/*}/$_bp_link"
    fi
  done
  if [[ "$_bp_src" == */* ]] && [ -r "${_bp_src%/*}/bashrc" ]; then
    # shellcheck source=/dev/null
    source "${_bp_src%/*}/bashrc"
  fi
  unset _bp_src _bp_link
fi
