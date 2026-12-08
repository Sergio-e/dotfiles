# Linux (Omarchy and Debian): sourced from the end of ~/.bashrc for interactive
# shells (after the distro's own defaults, so anything set here wins), and from
# ~/.bash_profile (Omarchy) or ~/.profile (Debian) for non-interactive login
# shells (`bash -lc`, scripts, agents) where ~/.bashrc returns early. macOS uses
# bash_profile.

if [[ "${BASH_SOURCE[0]}" == */* ]]; then
  _dotfiles_bin="${BASH_SOURCE[0]%/*}/bin"
else
  _dotfiles_bin="$PWD/bin"
fi
[[ ":$PATH:" == *":$_dotfiles_bin:"* ]] || export PATH="$_dotfiles_bin:$PATH"
[[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$PATH:$HOME/.local/bin"
unset _dotfiles_bin

# Vim only; overrides Omarchy's default editor.
export EDITOR="vim"
export VISUAL="vim"
export SUDO_EDITOR="vim"

export ATUIN_CONFIG_DIR="$HOME/.config/atuin"

# Runtimes for non-interactive login shells (`bash -lc`, scripts, agents).
# Interactive shells activate mise fully below (unless Omarchy already did).
[[ $- == *i* ]] || { command -v mise > /dev/null && eval "$(mise activate bash --shims)"; }

# ~/.extra is for settings that should not be committed, such as account
# selectors (CLAUDE_CONFIG_DIR, CODEX_HOME, OPENCODE_CONFIG_DIR).
for file in ~/.{aliases,extra}; do
  # shellcheck source=/dev/null
  [ -r "$file" ] && [ -f "$file" ] && source "$file"
done
unset file

# Interactive shells only from here on.
[[ $- == *i* ]] || return 0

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
shopt -s autocd globstar 2> /dev/null

# Share history across panes: append this shell's new lines, then read
# what other shells have appended since the last prompt.
# shellcheck disable=SC2128,SC2178
if [[ "$(declare -p PROMPT_COMMAND 2> /dev/null)" == "declare -a"* ]]; then
  [[ "${PROMPT_COMMAND[*]}" == *"history -a"* ]] || PROMPT_COMMAND+=("history -a; history -n")
elif [[ "${PROMPT_COMMAND:-}" != *"history -a"* ]]; then
  PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ;} history -a; history -n"
fi

# Load bash-completion when the distro's ~/.bashrc didn't already.
if ! shopt -oq posix && ! declare -F _completion_loader > /dev/null; then
  if [ -r /usr/share/bash-completion/bash_completion ]; then
    # shellcheck source=/dev/null
    source /usr/share/bash-completion/bash_completion
  elif [ -r /etc/bash_completion ]; then
    # shellcheck source=/dev/null
    source /etc/bash_completion
  fi
fi

# Enable tab completion for the `g` alias. Arch and Debian lazy-load git's
# completion, so pull it in first when __git_complete is not defined yet.
if ! declare -F __git_complete > /dev/null; then
  if declare -F _comp_load > /dev/null; then
    _comp_load git
  elif declare -F __load_completion > /dev/null; then
    __load_completion git
  elif [ -r /usr/share/bash-completion/completions/git ]; then
    # shellcheck source=/dev/null
    source /usr/share/bash-completion/completions/git
  fi
fi
if declare -F __git_complete > /dev/null; then
  __git_complete g __git_main
fi

# Interactive tools: Omarchy already initializes mise, fzf, zoxide and starship
# before sourcing this file; Debian does not. mise goes first so mise-managed
# CLI tools on Debian (bat, fzf, zoxide, starship, atuin) are on PATH.
if ! declare -F _mise_hook > /dev/null && command -v mise > /dev/null; then
  eval "$(mise activate bash)"
fi
command -v bat > /dev/null && export MANPAGER="sh -c 'col -bx | bat -l man -p'"
if ! declare -F __fzf_cd__ > /dev/null && command -v fzf > /dev/null; then
  eval "$(fzf --bash)"
fi
if ! declare -F __zoxide_z > /dev/null && command -v zoxide > /dev/null; then
  eval "$(zoxide init bash)"
fi
if ! declare -F starship_precmd > /dev/null && command -v starship > /dev/null; then
  eval "$(starship init bash)"
fi

# Shell history (config/atuin/config.toml). Runs after fzf (takes Ctrl-R and Up)
# and after starship so bash-preexec wraps PROMPT_COMMAND without clobbering it.
command -v atuin > /dev/null && eval "$(atuin init bash)"
