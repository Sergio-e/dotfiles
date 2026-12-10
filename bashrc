# Shared Bash config for macOS, Omarchy and Debian.
#
# Linked to ~/.bashrc on macOS (sourced by ~/.bash_profile for login shells and
# directly by interactive non-login shells). On Omarchy and Debian, sourced from
# the end of ~/.bashrc (so ours wins over distro defaults) and from
# ~/.bash_profile or ~/.profile for non-interactive login shells (`bash -lc`,
# scripts, agents) where distro ~/.bashrc returns early.
#
# Everything above the interactive guard also reaches non-interactive login
# shells: paths, settings, private account selectors and mise's shims.
# Completion, key bindings, history and the prompt load below it.

_dotfiles_src="$(readlink -f "${BASH_SOURCE[0]}" 2> /dev/null || printf '%s' "${BASH_SOURCE[0]}")"
if [[ "$_dotfiles_src" == */* ]]; then
  _dotfiles_bin="${_dotfiles_src%/*}/bin"
else
  _dotfiles_bin="$PWD/bin"
fi
[[ ":$PATH:" == *":$_dotfiles_bin:"* ]] || export PATH="$_dotfiles_bin:$PATH"
[[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$PATH:$HOME/.local/bin"
unset _dotfiles_src _dotfiles_bin

# Ensure Homebrew is on PATH for macOS non-login shells launched without it.
[ -z "${HOMEBREW_PREFIX:-}" ] && [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"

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

# Autocorrect typos in path names when using `cd`
shopt -s cdspell

# Type a directory name to cd into it; `**` matches across directories
shopt -s autocd globstar 2> /dev/null  # bash 4+; macOS bash 3.2 lacks both

# Load bash-completion when the distro's ~/.bashrc didn't already.
if [ -r "${HOMEBREW_PREFIX:-}/etc/profile.d/bash_completion.sh" ]; then
  # Ensure existing Homebrew v1 completions continue to work
  export BASH_COMPLETION_COMPAT_DIR="$HOMEBREW_PREFIX/etc/bash_completion.d"
  # shellcheck source=/dev/null
  source "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh"
elif ! shopt -oq posix && ! declare -F _completion_loader > /dev/null; then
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
# before sourcing this file; macOS and Debian do not. mise goes first so
# mise-managed CLI tools on Debian (bat, fzf, zoxide, starship, atuin) are on PATH.
if ! declare -F _mise_hook > /dev/null && command -v mise > /dev/null; then
  eval "$(mise activate bash)"
fi
command -v bat > /dev/null && export MANPAGER="sh -c 'col -bx | bat -l man -p'"
if command -v yazi > /dev/null; then
  # Official wrapper so quitting Yazi updates the shell's working directory.
  y() {
    local tmp cwd
    tmp="$(mktemp -t "yazi-cwd.XXXXXX")" || return
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp" || true
    rm -f -- "$tmp"
    if [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && [ -d "$cwd" ]; then
      builtin cd -- "$cwd" || return
    fi
  }
fi
# fzf: config file, fd-backed search (respects .gitignore), and bat/eza previews.
# The variables below are read at invocation time, so they apply everywhere.
# Omarchy loads fzf's key bindings before sourcing this file but not its
# completion, so `**<Tab>` and the _fzf_* hooks stay unused there. Its own
# `ff` alias also wins over bin/ff; its `eff` and `sff` depend on that alias.
if command -v fzf > /dev/null; then
  [ -r "$HOME/.config/fzf/fzfrc" ] && export FZF_DEFAULT_OPTS_FILE="$HOME/.config/fzf/fzfrc"
  if command -v fd > /dev/null; then
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
    export FZF_CTRL_T_COMMAND='fd --hidden --follow --exclude .git'
    export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
    _fzf_compgen_path() {
      fd --hidden --follow --exclude .git . "$1"
    }
    _fzf_compgen_dir() {
      fd --type d --hidden --follow --exclude .git . "$1"
    }
  fi
  if [ -x "$HOME/.config/fzf/preview.sh" ]; then
    export FZF_CTRL_T_OPTS="--preview '\"$HOME/.config/fzf/preview.sh\" {}'"
    export FZF_ALT_C_OPTS="--preview '\"$HOME/.config/fzf/preview.sh\" {}'"
    export _ZO_FZF_OPTS="--exact --no-sort --keep-right --tabstop=1 --exit-0 --bind=ctrl-z:ignore,btab:up,tab:down --preview '\"$HOME/.config/fzf/preview.sh\" {2}'"
    _fzf_comprun() {
      local command=$1
      shift
      case "$command" in
        # No preview for variables: it would put their values (tokens) on screen.
        export|unset|printenv|kill|unalias) fzf "$@" ;;
        ssh) fzf --preview 'ssh -G {} | awk "/^(hostname|user|port|identityfile) /"' "$@" ;;
        *)   fzf --preview "\"$HOME/.config/fzf/preview.sh\" {}" "$@" ;;
      esac
    }
  fi
  if ! declare -F __fzf_cd__ > /dev/null; then
    eval "$(fzf --bash)"
  fi
  # Alias Alt-C (`\ec`, directory cd picker) to Ctrl-G for keyboards without Alt.
  bind -m emacs-standard '"\C-g": "\ec"'
fi
if ! declare -F __zoxide_z > /dev/null && command -v zoxide > /dev/null; then
  eval "$(zoxide init bash)"
fi
if ! declare -F starship_precmd > /dev/null && command -v starship > /dev/null; then
  eval "$(starship init bash)"
fi

# Shell history (config/atuin/config.toml). Runs after fzf (takes Ctrl-R and Up)
# and after starship so bash-preexec wraps PROMPT_COMMAND without clobbering it.
# When Atuin is active, keep Bash history in-memory only: bash-preexec strips
# ignorespace from HISTCONTROL, which would leak space-prefixed commands into
# plaintext ~/.bash_history even when Atuin ignores them.
HISTSIZE=100000
if command -v atuin > /dev/null; then
  unset HISTFILE
  eval "$(atuin init bash)"
else
  shopt -s histappend
  HISTFILESIZE=100000
  HISTCONTROL=ignoreboth
  HISTTIMEFORMAT='%F %T '
  # Share history across panes: append this shell's new lines, then read
  # what other shells have appended since the last prompt.
  # shellcheck disable=SC2128,SC2178
  if [[ "$(declare -p PROMPT_COMMAND 2> /dev/null)" == "declare -a"* ]]; then
    [[ "${PROMPT_COMMAND[*]}" == *"history -a"* ]] || PROMPT_COMMAND+=("history -a; history -n")
  elif [[ "${PROMPT_COMMAND:-}" != *"history -a"* ]]; then
    PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ;} history -a; history -n"
  fi
fi
