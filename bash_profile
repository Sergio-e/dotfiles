# PROMPT_COMMAND calls functions defined further down. Drop any inherited
# copy so a startup cut short by Ctrl-C can't call them before they exist.
unset PROMPT_COMMAND

# macOS login shell. Omarchy keeps its own ~/.bashrc and sources `bashrc`.

export PATH="$HOME/code/dotfiles/bin:$PATH:$HOME/.local/bin"

export EDITOR="vim";
export BASH_SILENCE_DEPRECATION_WARNING=1

# macOS hands us LC_CTYPE=UTF-8 but leaves LANG empty, so every other LC_*
# category has nothing to fall back to. bash-completion warns about
# LC_COLLATE on that. Set it before anything sources completions below.
export LANG="${LANG:-en_US.UTF-8}"

export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# Set PATH, MANPATH, etc., for Homebrew.
eval "$(/opt/homebrew/bin/brew shellenv)"
export PATH="/opt/homebrew/opt/postgresql@17/bin:$PATH" # keg-only: psql, pg_config
# `brew bundle` would otherwise upgrade everything, pinned pgvector included.
export HOMEBREW_BUNDLE_NO_UPGRADE=1

# ~/.extra is for settings that should not be committed.
for file in ~/.{bash_prompt,aliases,extra}; do
	[ -r "$file" ] && [ -f "$file" ] && source "$file";
done;
unset file;

# fzf completion and Ctrl-T / Ctrl-R / Alt-C key bindings
command -v fzf > /dev/null && eval "$(fzf --bash)"

### NVM
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# Run 'nvm use' automatically every time there's
# a .nvmrc file in the directory. Also, revert to default
# version when entering a directory without .nvmrc

enter_directory() {
if [[ $PWD == $PREV_PWD ]]; then
    return
fi
PREV_PWD=$PWD
if [[ -f ".nvmrc" ]]; then
    nvm use
    NVM_DIRTY=true
elif [[ $NVM_DIRTY = true ]]; then
    nvm use default
    NVM_DIRTY=false
fi
}

PROMPT_COMMAND=enter_directory
### NVM

# Case-insensitive globbing (used in pathname expansion)
shopt -s nocaseglob;

# Append to the Bash history file, rather than overwriting it
shopt -s histappend;

# Autocorrect typos in path names when using `cd`
shopt -s cdspell;

# Enable some Bash 4 features when possible:
# * `autocd`, e.g. `**/qux` will enter `./foo/bar/baz/qux`
# * Recursive globbing, e.g. `echo **/*.txt`
for option in autocd globstar; do
	shopt -s "$option" 2> /dev/null;
done;

# Add tab completion for many Bash commands
if [ -r "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh" ]; then
	# Ensure existing Homebrew v1 completions continue to work
	export BASH_COMPLETION_COMPAT_DIR="$HOMEBREW_PREFIX/etc/bash_completion.d";
	source "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh";
fi;

# Share history across panes: append this shell's new lines, then read
# what other shells have appended since the last prompt.
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ;} history -a; history -n"

eval "$(rbenv init -)"
eval "$(zoxide init bash)"

# Enable tab completion for the `g` alias. Completing an alias needs
# __git_complete (from git's bash completion), not `complete -F _git`.
if declare -F __git_complete > /dev/null; then
	__git_complete g __git_main;
fi;

[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
