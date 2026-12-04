#!/usr/bin/env bash
#
# Set up these dotfiles on macOS or Omarchy (Arch). Safe to re-run: every
# step checks for its own result first, and anything already in the right
# place is left alone.
#
#   ./install.sh            # link dotfiles, then print what else to do
#   ./install.sh --brew     # macOS: also run `brew bundle install`
#   ./install.sh --all      # --brew plus tpm, vim-plug, and the login shell
#
# macOS: list this Mac's Homebrew profiles in ~/.config/dotfiles/brew-profiles
# first (see Brewfile).
#
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
OS="$(uname -s)"
DO_BREW=0
DO_EXTRAS=0

for arg in "$@"; do
  case "$arg" in
    --brew) DO_BREW=1 ;;
    --all)  DO_BREW=1; DO_EXTRAS=1 ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg (try --help)" >&2; exit 1 ;;
  esac
done

info() { printf '  %s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }

# link <repo-relative source> <absolute destination>
link() {
  local src="$DOTFILES/$1" dst="$2"

  if [ ! -e "$src" ]; then
    info "SKIP  $2 (missing in repo: $1)"
    return
  fi

  # Already resolves to the repo file, directly or through a linked parent.
  if [ "$dst" -ef "$src" ]; then
    info "ok    ${dst/#"$HOME"/\~}"
    return
  fi

  mkdir -p "$(dirname "$dst")"

  # Move anything real out of the way rather than destroying it. A symlink
  # that points somewhere else is replaced without ceremony.
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    mkdir -p "$BACKUP"
    mv "$dst" "$BACKUP/"
    info "moved existing ${dst/#"$HOME"/\~} to ${BACKUP/#"$HOME"/\~}/"
  fi

  ln -sfn "$src" "$dst"
  info "link  ${dst/#"$HOME"/\~} -> $1"
}

# prune <absolute destination>: drop a link an earlier version of this script
# made. Only ever removes a symlink that points into this repo.
prune() {
  local dst="$1"
  if [ -L "$dst" ] && [[ "$(readlink "$dst")" == "$DOTFILES"/* ]]; then
    rm "$dst"
    info "prune ${dst/#"$HOME"/\~}"
  fi
}

# hook <file> <line>: make sure <file> contains <line>. For configs Omarchy
# owns and rewrites during updates: ours is sourced from the end of its file
# instead of being linked over it.
hook() {
  local file="$1" line="$2"
  if grep -qsF -- "$line" "$file"; then
    info "ok    ${file/#"$HOME"/\~} sources ours"
  else
    mkdir -p "$(dirname "$file")"
    printf '\n# dotfiles\n%s\n' "$line" >> "$file"
    info "hook  ${file/#"$HOME"/\~}"
  fi
}

step "Linking dotfiles"
link aliases                  "$HOME/.aliases"
link gitconfig                "$HOME/.gitconfig"
link gitignore                "$HOME/.gitignore"
link vim/vimrc                "$HOME/.vimrc"
link config/herdr/config.toml "$HOME/.config/herdr/config.toml"
link config/herdr/navigate.sh "$HOME/.config/herdr/navigate.sh"
link config/starship.toml    "$HOME/.config/starship.toml"
prune "$HOME/.fzf.bash"
prune "$HOME/.git_template"
prune "$HOME/.config/tmuxinator/dotfiles.yml"
prune "$HOME/.config/tmuxinator/rails.yml"

# Homebrew reads brew.env from here (XDG_CONFIG_HOME/homebrew when that is set).
BREW_CONFIG="${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/homebrew}"
BREW_CONFIG="${BREW_CONFIG:-$HOME/.homebrew}"
BREW_PROFILES="$HOME/.config/dotfiles/brew-profiles"

# profile_selected <name>: is <name> listed in this Mac's brew-profiles?
profile_selected() {
  [ -f "$BREW_PROFILES" ] && sed 's/#.*//' "$BREW_PROFILES" | tr -d ' \t' | grep -qx "$1"
}

case "$OS" in
  Darwin)
    link bash_profile         "$HOME/.bash_profile"
    link gitconfig_macos      "$HOME/.gitconfig_macos"
    link homebrew/brew.env    "$BREW_CONFIG/brew.env"
    link claude/hooks/mise-env.sh "$HOME/.claude/hooks/mise-env.sh"
    link claude/statusline.sh "$HOME/.claude/statusline.sh"
    # Each skill on its own, never the whole folders: other tools (such as
    # `rex skill setup`) install their own skills there.
    for skill in "$DOTFILES"/agents/skills/*/; do
      skill="$(basename "$skill")"
      link "agents/skills/$skill" "$HOME/.agents/skills/$skill"
      link "agents/skills/$skill" "$HOME/.claude/skills/$skill"
    done
    link tmux.conf            "$HOME/.tmux.conf"
    link config/mise/config.toml "$HOME/.config/mise/config.toml"
    link config/ghostty/config.ghostty "$HOME/.config/ghostty/config.ghostty"
    prune "$HOME/.bash_prompt"
    prune "$HOME/.config/nvim"
    prune "$HOME/.config/alacritty/alacritty.toml"
    ;;
  Linux)
    # Omarchy owns the shell rc, the terminal and the editor setup, so only
    # the desktop configs are linked.
    link config/hypr          "$HOME/.config/hypr"
    hook "$HOME/.bashrc" "[ -f \"$DOTFILES/bashrc\" ] && source \"$DOTFILES/bashrc\""
    # tmux reads ~/.tmux.conf first and ~/.config/tmux/tmux.conf (Omarchy's)
    # second, so a ~/.tmux.conf link loses every setting both files make,
    # prefix included. Sourced from the end of Omarchy's file, ours wins.
    hook "$HOME/.config/tmux/tmux.conf" "source-file \"$DOTFILES/tmux.conf\""
    prune "$HOME/.tmux.conf"
    prune "$HOME/.config/walker"
    prune "$HOME/.config/waybar"
    ;;
esac

if [ "$OS" = Darwin ]; then
  step "Claude Code settings"
  # Merged rather than linked: ~/.claude/settings.json also holds private,
  # machine-specific settings and hooks other tools add.
  settings="$HOME/.claude/settings.json"
  if [ ! -x /usr/bin/jq ]; then
    info "SKIP  /usr/bin/jq not found"
  else
    [ -f "$settings" ] || { mkdir -p "$(dirname "$settings")"; echo '{}' > "$settings"; }
    merged="$(/usr/bin/jq --slurpfile ours "$DOTFILES/claude/settings.json" -f "$DOTFILES/claude/merge.jq" "$settings")"
    if [ "$merged" = "$(/usr/bin/jq . "$settings")" ]; then
      info "ok    ~/.claude/settings.json"
    else
      mkdir -p "$BACKUP"
      cp "$settings" "$BACKUP/claude-settings.json"
      printf '%s\n' "$merged" > "$settings"
      info "merge ~/.claude/settings.json (previous copy in ${BACKUP/#"$HOME"/\~}/)"
    fi
  fi
fi

step "Git identity"
# gitconfig deliberately carries no name/email; they live here and are not
# tracked, so a work machine and a personal one can differ.
if [ -f "$HOME/.gitconfig_local" ]; then
  info "ok    ~/.gitconfig_local exists"
else
  cat > "$HOME/.gitconfig_local" <<'LOCAL'
[user]
  name =
  email =
LOCAL
  info "created ~/.gitconfig_local - fill in name and email"
fi
if profile_selected rails && ! git config --file "$HOME/.gitconfig_local" --get credential.https://git.heroku.com.helper > /dev/null; then
  info "rails profile: add Heroku's git credential helper to ~/.gitconfig_local:"
  info "  git config --file ~/.gitconfig_local credential.https://git.heroku.com.helper '!heroku git:credentials'"
fi

if [ "$DO_BREW" -eq 1 ] && [ "$OS" != Darwin ]; then
  info "--brew is macOS only; skipping."
elif [ "$DO_BREW" -eq 1 ]; then
  step "Homebrew packages"
  if ! command -v brew > /dev/null 2>&1; then
    info "Homebrew not installed. See https://brew.sh, then re-run."
  elif [ ! -f "$BREW_PROFILES" ]; then
    info "List this Mac's profiles in ${BREW_PROFILES/#"$HOME"/\~} first, one per line,"
    info "from: baseline rails legacy-db personal work agent-apps. For example:"
    info "  mkdir -p ~/.config/dotfiles && printf 'baseline\\n' > ${BREW_PROFILES/#"$HOME"/\~}"
  else
    # Always this absolute path, for install, check and cleanup alike.
    brew bundle install --file="$DOTFILES/Brewfile"
  fi
fi

if [ "$DO_EXTRAS" -eq 1 ]; then
  step "tmux plugin manager"
  if [ -d "$HOME/.tmux/plugins/tpm" ]; then
    info "ok    ~/.tmux/plugins/tpm exists"
  else
    git clone --depth 1 https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
    info "cloned tpm - press prefix + I inside tmux to install plugins"
  fi

  step "vim-plug"
  if [ -f "$HOME/.vim/autoload/plug.vim" ]; then
    info "ok    vim-plug installed"
  else
    curl -fLo "$HOME/.vim/autoload/plug.vim" --create-dirs \
      https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
    info "installed vim-plug - run :PlugInstall in vim"
  fi
fi

if [ "$DO_EXTRAS" -eq 1 ] && [ "$OS" = Darwin ]; then
  step "Login shell"
  BREW_BASH=""
  command -v brew > /dev/null 2>&1 && BREW_BASH="$(brew --prefix)/bin/bash"
  if [ ! -x "$BREW_BASH" ]; then
    info "Homebrew bash not found; skipping."
  elif [ "$SHELL" = "$BREW_BASH" ]; then
    info "ok    already $BREW_BASH"
  else
    # Both steps need a password, so ask rather than surprise the user.
    info "Login shell is $SHELL, not $BREW_BASH."
    info "To switch (needs sudo):"
    info "  echo '$BREW_BASH' | sudo tee -a /etc/shells"
    info "  chsh -s '$BREW_BASH'"
  fi
fi

step "Done"
[ -d "$BACKUP" ] && info "Replaced files are in ${BACKUP/#"$HOME"/\~}/"
case "$OS" in
  Darwin)
    cat <<'NEXT'
  Then:
    - mise install   (Ruby, Node, uv and agent-browser from config/mise/config.toml)
    - ./install.sh --all   (if not run yet: brew bundle, tpm, vim-plug, login shell)
NEXT
    if [ -f /opt/homebrew/lib/pam/pam_reattach.so ] && ! grep -qs pam_reattach /etc/pam.d/sudo_local; then
      cat <<'PAM'
    - Touch ID for sudo, inside tmux too (needs sudo):
        printf '%s\n' 'auth       optional       /opt/homebrew/lib/pam/pam_reattach.so ignore_ssh' \
          'auth       sufficient     pam_tid.so' | sudo tee /etc/pam.d/sudo_local
PAM
    fi
    ;;
  Linux) cat <<'NEXT' ;;
  Not handled here, by design. Omarchy does not ship these:
    - omarchy-pkg-add vim git-delta   (vimrc, gitconfig pager)
    - herdr   (config/herdr is linked; install from https://herdr.dev)
NEXT
esac
