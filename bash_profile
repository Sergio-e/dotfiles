# macOS login shell. Omarchy keeps its own ~/.bashrc and sources `bashrc`.
#
# Everything above the interactive guard also reaches non-interactive login
# shells (`bash -lc`, scripts, agents): paths, settings, private account
# selectors and mise's shims. Completion, key bindings, history and the
# prompt load below it.

[[ ":$PATH:" == *":$HOME/code/dotfiles/bin:"* ]] || export PATH="$HOME/code/dotfiles/bin:$PATH"
[[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$PATH:$HOME/.local/bin"

# Docker Desktop CLI tools
[[ ":$PATH:" == *":$HOME/.docker/bin:"* ]] || export PATH="$PATH:$HOME/.docker/bin"

export EDITOR="vim"
export VISUAL="vim"

# macOS hands us LC_CTYPE=UTF-8 but leaves LANG empty, so every other LC_*
# category has nothing to fall back to. bash-completion warns about
# LC_COLLATE on that. Set it before anything sources completions below.
export LANG="${LANG:-en_US.UTF-8}"

export ATUIN_CONFIG_DIR="$HOME/.config/atuin"

# Set PATH, MANPATH, etc., for Homebrew. Homebrew's own settings live in
# ~/.homebrew/brew.env (homebrew/brew.env), which every brew command reads.
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
# Keg-only PostgreSQL 19 (psql, pg_config)
if [ -d /opt/homebrew/opt/postgresql@19/bin ] && [[ ":$PATH:" != *":/opt/homebrew/opt/postgresql@19/bin:"* ]]; then
  export PATH="/opt/homebrew/opt/postgresql@19/bin:$PATH"
fi

command -v bat > /dev/null && export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# Runtimes for shells that never show a prompt. Interactive shells activate
# mise fully below, which also applies a project's [env].
command -v mise > /dev/null && eval "$(mise activate bash --shims)"

# ~/.extra is for settings that should not be committed, such as account
# selectors (CLAUDE_CONFIG_DIR, CODEX_HOME, OPENCODE_CONFIG_DIR).
for file in ~/.{aliases,extra}; do
  # shellcheck source=/dev/null
  [ -r "$file" ] && [ -f "$file" ] && source "$file"
done
unset file

# Interactive shells only from here on.
[[ $- == *i* ]] || return

# fzf completion and Ctrl-T / Ctrl-R / Alt-C key bindings
command -v fzf > /dev/null && eval "$(fzf --bash)"

# Case-insensitive globbing (used in pathname expansion)
shopt -s nocaseglob

# Append to the Bash history file, rather than overwriting it
shopt -s histappend

# Keep a long, timestamped history; skip duplicates and lines starting with a space
HISTSIZE=100000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth
HISTTIMEFORMAT='%F %T '

# Autocorrect typos in path names when using `cd`
shopt -s cdspell

# Type a directory name to cd into it; `**` matches across directories
shopt -s autocd globstar 2> /dev/null  # bash 4+; macOS bash 3.2 lacks both

# Add tab completion for many Bash commands
if [ -r "${HOMEBREW_PREFIX:-}/etc/profile.d/bash_completion.sh" ]; then
  # Ensure existing Homebrew v1 completions continue to work
  export BASH_COMPLETION_COMPAT_DIR="$HOMEBREW_PREFIX/etc/bash_completion.d"
  # shellcheck source=/dev/null
  source "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh"
fi

# Share history across panes: append this shell's new lines, then read
# what other shells have appended since the last prompt.
# shellcheck disable=SC2128,SC2178
if [[ "$(declare -p PROMPT_COMMAND 2> /dev/null)" == "declare -a"* ]]; then
  [[ "${PROMPT_COMMAND[*]}" == *"history -a"* ]] || PROMPT_COMMAND+=("history -a; history -n")
elif [[ "${PROMPT_COMMAND:-}" != *"history -a"* ]]; then
  PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ;} history -a; history -n"
fi

# Ruby, Node and the rest, from ~/.config/mise/config.toml or the project
command -v mise > /dev/null && eval "$(mise activate bash)"
command -v zoxide > /dev/null && eval "$(zoxide init bash)"

# Enable tab completion for the `g` alias. Completing an alias needs
# __git_complete (from git's bash completion), not `complete -F _git`.
if declare -F __git_complete > /dev/null; then
  __git_complete g __git_main
fi

# Prompt (config/starship.toml). Initialize before atuin so both hook PROMPT_COMMAND cleanly.
command -v starship > /dev/null && eval "$(starship init bash)"

# Shell history (config/atuin/config.toml). Runs after fzf (takes Ctrl-R and Up)
# and after starship so bash-preexec wraps PROMPT_COMMAND without clobbering it.
command -v atuin > /dev/null && eval "$(atuin init bash)"
