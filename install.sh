#!/usr/bin/env bash
#
# Set up these dotfiles on macOS, Omarchy (Arch), or Debian. Safe to re-run:
# every step checks for its own result first, and anything already in the
# right place is left alone.
#
#   ./install.sh            # link dotfiles, then print what else to do
#   ./install.sh --packages # install packages (macOS: Brewfile; Omarchy/Debian: packages)
#   ./install.sh --brew     # macOS alias for --packages
#   ./install.sh --all      # --packages plus vim-plug, hostname, tpm (not Debian), login shell (macOS)
#   ./install.sh --main     # macOS: main Mac desktop assignments and login apps
#
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_REAL="$(cd "$DOTFILES" && pwd -P)"
BACKUP_ROOT="$HOME/.dotfiles-backup"
BACKUP=""
TMP_FILES=()
trap 'rm -f ${TMP_FILES[@]+"${TMP_FILES[@]}"}' EXIT
OS="$(uname -s)"
if [ "$OS" = Darwin ] && [ -d /opt/homebrew/bin ] && [[ ":$PATH:" != *":/opt/homebrew/bin:"* ]]; then
  PATH="/opt/homebrew/bin:$PATH"
fi
PLATFORM="unknown"
case "$OS" in
  Darwin) PLATFORM="macos" ;;
  Linux)
    if [ -d /usr/share/omarchy ] || command -v omarchy-pkg-add > /dev/null 2>&1; then
      PLATFORM="omarchy"
    elif [ -f /etc/debian_version ] || command -v apt-get > /dev/null 2>&1; then
      PLATFORM="debian"
    fi
    ;;
esac
# Load account selectors from ~/.extra unless the caller set them explicitly.
if [ -r "$HOME/.extra" ] && [ -f "$HOME/.extra" ]; then
  if [ -z "${CLAUDE_CONFIG_DIR+x}" ]; then
    _extra_claude="$(bash -c 'source "$1" > /dev/null 2>&1 || true; printf "%s" "${CLAUDE_CONFIG_DIR:-}"' _ "$HOME/.extra")"
    [ -n "$_extra_claude" ] && CLAUDE_CONFIG_DIR="$_extra_claude"
    unset _extra_claude
  fi
  if [ -z "${CODEX_HOME+x}" ]; then
    _extra_codex="$(bash -c 'source "$1" > /dev/null 2>&1 || true; printf "%s" "${CODEX_HOME:-}"' _ "$HOME/.extra")"
    [ -n "$_extra_codex" ] && CODEX_HOME="$_extra_codex"
    unset _extra_codex
  fi
fi
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
JQ=""
find_jq() {
  JQ="$(command -v jq 2> /dev/null || true)"
  [ -z "$JQ" ] && [ -x /usr/bin/jq ] && JQ=/usr/bin/jq
  true
}
find_jq
DO_PACKAGES=0
DO_BREW_FLAG=0
DO_EXTRAS=0
DO_MAIN=0

for arg in "$@"; do
  case "$arg" in
    --packages) DO_PACKAGES=1 ;;
    --brew)     DO_BREW_FLAG=1; [ "$OS" = Darwin ] && DO_PACKAGES=1 ;;
    --all)      DO_PACKAGES=1; DO_EXTRAS=1 ;;
    --main)     DO_MAIN=1 ;;
    -h|--help)  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)          echo "unknown option: $arg (try --help)" >&2; exit 1 ;;
  esac
done

info() { printf '  %s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }

as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

# ask_yn <prompt> <default Y|N>: interactive yes/no prompt (returns 0 for yes).
ask_yn() {
  local prompt="$1" default="${2:-N}" hint="[y/N]" reply=""
  [ "$default" = Y ] && hint="[Y/n]"
  while true; do
    printf '  %s %s ' "$prompt" "$hint"
    if ! IFS= read -r reply; then
      printf '\n'
      [ "$default" = Y ] && return 0 || return 1
    fi
    case "$reply" in
      "")                [ "$default" = Y ] && return 0 || return 1 ;;
      [Yy]|[Yy][Ee][Ss]) return 0 ;;
      [Nn]|[Nn][Oo])     return 1 ;;
      *)                 info "Please answer y or n." ;;
    esac
  done
}

APT_UPDATED=0
apt_installed() {
  [ "$(dpkg-query -W -f='${Status}' "$1" 2> /dev/null || true)" = "install ok installed" ]
}

apt_all_installed() {
  local pkg
  for pkg in "$@"; do
    apt_installed "$pkg" || return 1
  done
}

apt_install_missing() {
  local pkg missing=()
  for pkg in "$@"; do
    apt_installed "$pkg" || missing+=("$pkg")
  done
  if [ "${#missing[@]}" -eq 0 ]; then
    return 0
  fi
  if [ "$APT_UPDATED" -eq 0 ]; then
    as_root apt-get update
    APT_UPDATED=1
  fi
  info "install apt: ${missing[*]}"
  as_root apt-get install -y "${missing[@]}"
}

# Distinguish Superlogical's Rex from Debian's unrelated Perl `rex` package.
has_rex() {
  command -v rex > /dev/null 2>&1 && rex server --help > /dev/null 2>&1
}

rex_service_installed() {
  systemctl --user is-enabled --quiet rex.socket 2> /dev/null
}

# git_version_at_least <major> <minor>: true if installed git is >= major.minor.
git_version_at_least() {
  local want_major="$1" want_minor="$2" ver major minor
  ver="$(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null git --version 2> /dev/null || true)"
  [[ "$ver" =~ ([0-9]+)\.([0-9]+) ]] || return 1
  major="${BASH_REMATCH[1]}"
  minor="${BASH_REMATCH[2]}"
  (( 10#$major > want_major || (10#$major == want_major && 10#$minor >= want_minor) ))
}

# ensure_backup_dir: lazily create a private (0700) per-run backup directory.
ensure_backup_dir() {
  if [ -z "$BACKUP" ]; then
    (umask 077 && mkdir -p "$BACKUP_ROOT")
    chmod 700 "$BACKUP_ROOT"
    BACKUP="$(umask 077 && mktemp -d "$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-XXXXXX")"
    chmod 700 "$BACKUP"
  fi
}

# backup_rel <absolute path> <fallback relative path>: relative path inside $BACKUP.
backup_rel() {
  local path="$1" fallback="$2"
  if [[ "$path" == "$HOME"/* ]]; then
    printf '%s\n' "${path#"$HOME"/}"
  else
    printf '%s\n' "$fallback"
  fi
}

# backup_copy <absolute path> <fallback relative path>: copy a file into $BACKUP
# and store its backup-relative path in BACKUP_LAST_REL (never run in a subshell
# so $BACKUP stays populated in the parent shell).
BACKUP_LAST_REL=""
backup_copy() {
  local src="$1"
  BACKUP_LAST_REL="$(backup_rel "$src" "$2")"
  ensure_backup_dir
  (umask 077 && mkdir -p "$(dirname "$BACKUP/$BACKUP_LAST_REL")")
  cp -p "$src" "$BACKUP/$BACKUP_LAST_REL"
}

# resolve_link <path>: follow a symlink chain to a canonical path (resolving
# any `..` segments when the parent directory exists).
resolve_link() {
  local target="$1" link dir base
  while [ -L "$target" ]; do
    link="$(readlink "$target")"
    if [[ "$link" == /* ]]; then
      target="$link"
    else
      dir="$(dirname "$target")"
      target="$dir/$link"
    fi
  done
  dir="$(dirname "$target")"
  base="$(basename "$target")"
  if [ -d "$dir" ]; then
    dir="$(cd "$dir" && pwd -P)"
  fi
  printf '%s/%s\n' "$dir" "$base"
}

# points_into_repo <path>: true if <path> is a symlink whose canonical target
# lives inside this dotfiles checkout (handles relative symlinks too).
points_into_repo() {
  local dst="$1" resolved
  [ -L "$dst" ] || return 1
  resolved="$(resolve_link "$dst")"
  [[ "$resolved" == "$DOTFILES_REAL"/* ]]
}

# atomic_write <target> <source tmpfile>: atomically replace <target> in place.
# If <target> is a symlink outside this repo, updates the symlink's real target
# while preserving the symlink and its target's permissions (never reading the
# symlink's 0755 mode on macOS). Symlinks pointing into this repo are unlinked
# first so private settings never land in the checkout. New files default to 0600.
atomic_write() {
  local dst="$1" src="$2" real_dst dir stage
  if [ -L "$dst" ]; then
    if points_into_repo "$dst"; then
      rm "$dst"
      real_dst="$dst"
    else
      real_dst="$(resolve_link "$dst")"
    fi
  else
    real_dst="$dst"
  fi
  dir="$(dirname "$real_dst")"
  mkdir -p "$dir"
  stage="$(umask 077 && mktemp "$dir/.dotfiles-stage.XXXXXX")"
  TMP_FILES+=("$stage")
  cp "$src" "$stage"
  if [ -e "$real_dst" ]; then
    # Preserve existing target permissions (follow symlinks, never symlink mode).
    if [ "$OS" = Darwin ]; then
      chmod "$(stat -L -f '%Lp' "$real_dst")" "$stage" 2> /dev/null || chmod 600 "$stage"
    else
      chmod --reference="$real_dst" "$stage" 2> /dev/null || chmod 600 "$stage"
    fi
  else
    chmod 600 "$stage"
  fi
  mv -f "$stage" "$real_dst"
}

# find_tomllib_python: locate a Python 3.11+ binary with stdlib tomllib.
TOMLLIB_PYTHON=""
find_tomllib_python() {
  local py
  for py in python3 python3.14 python3.13 python3.12 python3.11; do
    if command -v "$py" > /dev/null 2>&1 && "$py" -c 'import tomllib' 2> /dev/null; then
      TOMLLIB_PYTHON="$(command -v "$py")"
      return 0
    fi
  done
  TOMLLIB_PYTHON=""
  return 1
}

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

  # Move anything real out of the way rather than destroying it, under its
  # path from home: two config.toml files must not land on one name. A
  # symlink that points somewhere else is replaced without ceremony.
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    local rel
    rel="$(backup_rel "$dst" "$(basename "$dst")")"
    ensure_backup_dir
    (umask 077 && mkdir -p "$(dirname "$BACKUP/$rel")")
    mv "$dst" "$BACKUP/$rel"
    info "moved existing ${dst/#"$HOME"/\~} to ${BACKUP/#"$HOME"/\~}/$rel"
  fi

  ln -sfn "$src" "$dst"
  info "link  ${dst/#"$HOME"/\~} -> $1"
}

# prune <absolute destination>: drop a link an earlier version of this script
# made. Only ever removes a symlink that points into this repo.
prune() {
  local dst="$1"
  if points_into_repo "$dst"; then
    rm "$dst"
    info "prune ${dst/#"$HOME"/\~}"
  fi
}

# hook <file> <line>: make sure <file> contains <line>. For configs Omarchy
# owns and rewrites during updates: ours is sourced from the end of its file
# instead of being linked over it.
hook() {
  local file="$1" line="$2"
  # Never append through a symlink pointing back into this repo (legacy setup).
  if points_into_repo "$file"; then
    rm "$file"
    info "migrate ${file/#"$HOME"/\~} (was symlink into repo)"
  fi
  if [ -f "$file" ] && grep -qsF -- "$line" "$file"; then
    info "ok    ${file/#"$HOME"/\~} sources ours"
  else
    mkdir -p "$(dirname "$file")"
    printf '\n# dotfiles\n%s\n' "$line" >> "$file"
    info "hook  ${file/#"$HOME"/\~}"
  fi
}

# ensure_gitconfig: keep ~/.gitconfig machine-owned so `git config --global`
# never writes into the public dotfiles checkout. Shared defaults (which include
# ~/.gitconfig_betterleaks and ~/.gitconfig_local in order) live at
# ~/.gitconfig_dotfiles.
ensure_gitconfig() {
  local gc="$HOME/.gitconfig"
  if [ -L "$gc" ] && { [ "$gc" -ef "$DOTFILES/gitconfig" ] || points_into_repo "$gc"; }; then
    rm "$gc"
    info "prune ~/.gitconfig"
  fi
  link gitconfig "$HOME/.gitconfig_dotfiles"

  local include_block
  include_block="$(cat <<'GITCFG'
# Machine-owned Git config. `git config --global` writes here instead of into
# the dotfiles checkout.
[include]
  path = ~/.gitconfig_dotfiles
GITCFG
)"

  if [ ! -e "$gc" ]; then
    local gc_tmp
    gc_tmp="$(mktemp)"
    TMP_FILES+=("$gc_tmp")
    printf '%s\n' "$include_block" > "$gc_tmp"
    atomic_write "$gc" "$gc_tmp"
    chmod 644 "$gc"
    info "set   ~/.gitconfig"
  elif grep -qsF -- "path = ~/.gitconfig_dotfiles" "$gc"; then
    info "ok    ~/.gitconfig"
  else
    local gc_tmp
    backup_copy "$gc" "gitconfig"
    gc_tmp="$(mktemp)"
    TMP_FILES+=("$gc_tmp")
    {
      printf '%s\n\n' "$include_block"
      cat "$gc"
    } > "$gc_tmp"
    atomic_write "$gc" "$gc_tmp"
    info "update ~/.gitconfig (previous copy in ${BACKUP/#"$HOME"/\~}/$BACKUP_LAST_REL)"
  fi
}

# add_login_item <app name>: open /Applications/<app>.app at login (macOS).
login_items=""
login_items_loaded=0
login_items_ok=0
add_login_item() {
  local app="$1"
  if [ "$login_items_loaded" -eq 0 ]; then
    if login_items="$(osascript -e 'tell application "System Events" to get the name of every login item' 2> /dev/null)"; then
      login_items_ok=1
    else
      login_items=""
      login_items_ok=0
      info "WARN  cannot read login items (System Events denied or headless); skipping login items"
    fi
    login_items_loaded=1
  fi
  if [ "$login_items_ok" -eq 0 ]; then
    return 0
  fi
  if [ ! -d "/Applications/$app.app" ]; then
    info "SKIP  $app at login (not installed)"
  elif [[ ", $login_items, " == *", $app, "* ]]; then
    info "ok    $app at login"
  elif osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"/Applications/$app.app\", hidden:false}" > /dev/null 2>&1; then
    login_items="${login_items:+$login_items, }$app"
    info "set   $app at login"
  else
    info "WARN  failed to add $app at login"
  fi
}

step "Linking dotfiles"
link aliases                  "$HOME/.aliases"
ensure_gitconfig
link gitignore                "$HOME/.gitignore"
link vim/vimrc                "$HOME/.vimrc"
link config/atuin/config.toml "$HOME/.config/atuin/config.toml"
link config/starship.toml     "$HOME/.config/starship.toml"
link config/bat/config        "$HOME/.config/bat/config"
link claude/hooks/mise-env.sh "$CLAUDE_DIR/hooks/mise-env.sh"
link claude/statusline.sh     "$CLAUDE_DIR/statusline.sh"
# Each skill on its own, never the whole folders: other tools (such as
# `rex skill setup`) install their own skills there.
for skill in "$DOTFILES"/agents/skills/*/; do
  skill="$(basename "$skill")"
  link "agents/skills/$skill" "$HOME/.agents/skills/$skill"
  link "agents/skills/$skill" "$CLAUDE_DIR/skills/$skill"
  link "agents/skills/$skill" "$HOME/.gemini/config/skills/$skill"
done
prune "$HOME/.fzf.bash"
prune "$HOME/.git_template"
prune "$HOME/.gitconfig_macos"
prune "$HOME/.config/tmuxinator/dotfiles.yml"
prune "$HOME/.config/tmuxinator/rails.yml"

# Homebrew reads brew.env from here (XDG_CONFIG_HOME/homebrew when that is set).
BREW_CONFIG="${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/homebrew}"
BREW_CONFIG="${BREW_CONFIG:-$HOME/.homebrew}"

case "$PLATFORM" in
  macos)
    link config/herdr/config.toml "$HOME/.config/herdr/config.toml"
    link config/herdr/navigate.sh "$HOME/.config/herdr/navigate.sh"
    link config/mise/config.toml  "$HOME/.config/mise/config.toml"
    link bash_profile             "$HOME/.bash_profile"
    link bashrc                   "$HOME/.bashrc"
    link homebrew/brew.env        "$BREW_CONFIG/brew.env"
    link tmux.conf                "$HOME/.tmux.conf"
    link config/ghostty/config.ghostty "$HOME/.config/ghostty/config.ghostty"
    prune "$HOME/.bash_prompt"
    prune "$HOME/.config/nvim"
    prune "$HOME/.config/alacritty/alacritty.toml"
    ;;
  omarchy)
    link config/herdr/config.toml "$HOME/.config/herdr/config.toml"
    link config/herdr/navigate.sh "$HOME/.config/herdr/navigate.sh"
    link config/mise/config.toml  "$HOME/.config/mise/config.toml"
    # Omarchy owns the shell rc and the tmux config, so beyond the shared
    # links above only the desktop config is linked; ours are sourced from
    # the end of Omarchy's files. Link individual entries inside config/hypr
    # so machine-local Hyprland files stay intact.
    prune "$HOME/.config/hypr"
    for hypr_entry in "$DOTFILES"/config/hypr/* "$DOTFILES"/config/hypr/.[!.]*; do
      [ -e "$hypr_entry" ] || continue
      hypr_name="$(basename "$hypr_entry")"
      link "config/hypr/$hypr_name" "$HOME/.config/hypr/$hypr_name"
    done
    hook "$HOME/.bashrc" "[ -f \"$DOTFILES/bashrc\" ] && source \"$DOTFILES/bashrc\""
    # Omarchy's ~/.bashrc returns on line 1 when non-interactive, so also hook
    # ~/.bash_profile for non-interactive login shells (`bash -lc`, agents).
    prune "$HOME/.bash_profile"
    if [ ! -f "$HOME/.bash_profile" ]; then
      {
        printf '[ -f ~/.profile ] && source ~/.profile\n'
        printf '[[ -f ~/.bashrc ]] && source ~/.bashrc\n'
      } > "$HOME/.bash_profile"
    fi
    hook "$HOME/.bash_profile" "[[ \$- != *i* && -f \"$DOTFILES/bashrc\" ]] && source \"$DOTFILES/bashrc\""
    # tmux reads ~/.tmux.conf first and ~/.config/tmux/tmux.conf (Omarchy's)
    # second, so a ~/.tmux.conf link loses every setting both files make,
    # prefix included. Sourced from the end of Omarchy's file, ours wins.
    hook "$HOME/.config/tmux/tmux.conf" "source-file \"$DOTFILES/tmux.conf\""
    prune "$HOME/.tmux.conf"
    prune "$HOME/.config/walker"
    prune "$HOME/.config/waybar"
    ;;
  debian)
    link debian/mise.toml     "$HOME/.config/mise/config.toml"
    hook "$HOME/.bashrc" "[ -f \"$DOTFILES/bashrc\" ] && source \"$DOTFILES/bashrc\""
    # Stock Debian ~/.bashrc returns early when non-interactive, so also hook
    # the login profile for non-interactive login shells (`bash -lc`, agents).
    # Keep the ~/.profile line POSIX-safe because /bin/sh may source it too.
    prune "$HOME/.bash_profile"
    if [ -f "$HOME/.bash_profile" ]; then
      hook "$HOME/.bash_profile" "[[ \$- != *i* && -f \"$DOTFILES/bashrc\" ]] && source \"$DOTFILES/bashrc\""
    else
      if [ ! -f "$HOME/.profile" ]; then
        # shellcheck disable=SC2016
        printf 'if [ -n "${BASH_VERSION:-}" ] && [ -f "$HOME/.bashrc" ]; then . "$HOME/.bashrc"; fi\n' > "$HOME/.profile"
      fi
      hook "$HOME/.profile" "if [ -n \"\${BASH_VERSION:-}\" ]; then case \$- in *i*) ;; *) if [ -f \"$DOTFILES/bashrc\" ]; then . \"$DOTFILES/bashrc\"; fi ;; esac; fi"
    fi
    prune "$HOME/.tmux.conf"
    prune "$HOME/.config/herdr/config.toml"
    prune "$HOME/.config/herdr/navigate.sh"
    ;;
  *)
    info "SKIP  unsupported platform ($OS); linked shared dotfiles only"
    ;;
esac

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

if [ "$DO_BREW_FLAG" -eq 1 ] && [ "$OS" != Darwin ]; then
  info "--brew is macOS only; use --packages on Linux."
fi

if [ "$DO_PACKAGES" -eq 1 ] && [ "$PLATFORM" = macos ]; then
  step "Homebrew packages"
  if ! command -v brew > /dev/null 2>&1; then
    info "Homebrew not installed. See https://brew.sh, then re-run."
  else
    brew bundle install --file="$DOTFILES/Brewfile"
  fi
elif [ "$DO_PACKAGES" -eq 1 ] && [ "$PLATFORM" = omarchy ]; then
  step "Omarchy packages"
  if ! command -v pacman > /dev/null 2>&1; then
    info "SKIP  pacman not found"
  else
    missing_pkgs=()
    missing_aur=()
    while read -r kind pkg _; do
      [[ -z "$kind" || "$kind" == \#* ]] && continue
      if pacman -T "$pkg" > /dev/null 2>&1 || { [ "${pkg%-bin}" != "$pkg" ] && pacman -T "${pkg%-bin}" > /dev/null 2>&1; }; then
        continue
      fi
      case "$kind" in
        pkg) missing_pkgs+=("$pkg") ;;
        aur) missing_aur+=("$pkg") ;;
        *)   info "SKIP  unknown package kind '$kind' for $pkg" ;;
      esac
    done < "$DOTFILES/omarchy/packages"

    if [ "${#missing_pkgs[@]}" -eq 0 ] && [ "${#missing_aur[@]}" -eq 0 ]; then
      info "ok    all packages installed"
    else
      if [ "${#missing_pkgs[@]}" -gt 0 ]; then
        info "install official: ${missing_pkgs[*]}"
        if command -v omarchy-pkg-add > /dev/null 2>&1; then
          omarchy-pkg-add "${missing_pkgs[@]}"
        elif command -v omarchy > /dev/null 2>&1; then
          omarchy pkg add "${missing_pkgs[@]}"
        else
          sudo pacman -S --needed "${missing_pkgs[@]}"
        fi
      fi
      if [ "${#missing_aur[@]}" -gt 0 ]; then
        info "install AUR: ${missing_aur[*]}"
        if command -v omarchy-pkg-aur-add > /dev/null 2>&1; then
          omarchy-pkg-aur-add "${missing_aur[@]}"
        elif command -v yay > /dev/null 2>&1; then
          yay -S --needed "${missing_aur[@]}"
        elif command -v paru > /dev/null 2>&1; then
          paru -S --needed "${missing_aur[@]}"
        else
          info "SKIP  no AUR helper found; install manually: ${missing_aur[*]}"
        fi
      fi
    fi
  fi
elif [ "$DO_PACKAGES" -eq 1 ] && [ "$PLATFORM" = debian ]; then
  step "Debian packages"
  if ! command -v apt-get > /dev/null 2>&1; then
    info "SKIP  apt-get not found"
  else
    core_pkgs=()
    while read -r pkg _; do
      [[ -z "$pkg" || "$pkg" == \#* ]] && continue
      core_pkgs+=("$pkg")
    done < "$DOTFILES/debian/packages"
    if apt_all_installed "${core_pkgs[@]}"; then
      info "ok    core apt packages"
    else
      apt_install_missing "${core_pkgs[@]}"
    fi
  fi

  step "Rex"
  if has_rex; then
    info "ok    rex installed"
  else
    info "installing Rex via Superlogical's Debian installer..."
    curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh
  fi

  step "mise"
  if command -v mise > /dev/null 2>&1 || [ -x "$HOME/.local/bin/mise" ]; then
    info "ok    mise installed"
  else
    info "installing mise..."
    curl -fsSL https://mise.run | sh
  fi
  [[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$HOME/.local/bin:$PATH"

  step "Optional VM bundles"
  # 1. Rex user service (systemd)
  if ! has_rex; then
    info "SKIP  Rex user service (rex not installed)"
  elif ! command -v systemctl > /dev/null 2>&1 || ! systemctl --user show-environment > /dev/null 2>&1; then
    info "SKIP  Rex user service (systemd user session unavailable)"
  elif rex_service_installed; then
    info "ok    Rex user service"
  elif [ ! -t 0 ]; then
    info "SKIP  Rex user service (non-interactive; run 'rex server install' manually)"
  elif ask_yn "Install Rex systemd user service (keeps Rex running at boot)?" Y; then
    rex server install
  else
    info "skip  Rex user service"
  fi

  # 2. Global runtimes (Ruby, Node, uv) + native build deps
  runtime_deps=(build-essential libssl-dev libyaml-dev zlib1g-dev libffi-dev libreadline-dev libgmp-dev)
  if [ "$HOME/.config/mise/conf.d/runtimes.toml" -ef "$DOTFILES/debian/mise-runtimes.toml" ]; then
    apt_install_missing "${runtime_deps[@]}"
    info "ok    runtimes & native build deps"
  elif [ ! -t 0 ]; then
    info "SKIP  runtimes & native build deps (non-interactive)"
  elif ask_yn "Install global runtimes (Ruby, Node, uv) and native build deps?" N; then
    apt_install_missing "${runtime_deps[@]}"
    link debian/mise-runtimes.toml "$HOME/.config/mise/conf.d/runtimes.toml"
  else
    info "skip  runtimes & native build deps"
  fi

  # 3. Extra CLI tools
  extra_apt=(btop shellcheck)
  if [ "$HOME/.config/mise/conf.d/extras.toml" -ef "$DOTFILES/debian/mise-extras.toml" ]; then
    apt_install_missing "${extra_apt[@]}"
    info "ok    extra CLI tools"
  elif [ ! -t 0 ]; then
    info "SKIP  extra CLI tools (non-interactive)"
  elif ask_yn "Install extra CLI tools (yq, glow, ast-grep, lefthook, worktrunk, btop, shellcheck)?" N; then
    apt_install_missing "${extra_apt[@]}"
    link debian/mise-extras.toml "$HOME/.config/mise/conf.d/extras.toml"
  else
    info "skip  extra CLI tools"
  fi

  # 4. Claude Code Linux sandbox deps
  sandbox_apt=(bubblewrap socat)
  if apt_all_installed "${sandbox_apt[@]}"; then
    info "ok    Claude Code sandbox deps (bubblewrap, socat)"
  elif [ ! -t 0 ]; then
    info "SKIP  Claude Code sandbox deps (non-interactive)"
  elif ask_yn "Install Claude Code Linux sandbox deps (bubblewrap, socat)?" N; then
    apt_install_missing "${sandbox_apt[@]}"
  else
    info "skip  Claude Code sandbox deps"
  fi

  step "mise tools"
  if command -v mise > /dev/null 2>&1; then
    (cd "$HOME" && mise install)
  else
    info "SKIP  mise not found"
  fi
fi

# Refresh jq lookup in case --packages just installed it (e.g. fresh Debian VM).
find_jq

step "Claude Code settings"
# Merged rather than linked: settings.json also holds private, machine-specific
# settings and hooks other tools add. Respects CLAUDE_CONFIG_DIR.
settings="$CLAUDE_DIR/settings.json"
settings_label="${settings/#"$HOME"/\~}"
if [ -z "$JQ" ]; then
  info "SKIP  jq not found"
else
  claude_tmp="$(mktemp)"
  TMP_FILES+=("$claude_tmp")
  if [ -s "$settings" ]; then
    "$JQ" --slurpfile ours "$DOTFILES/claude/settings.json" \
      --slurpfile retired "$DOTFILES/claude/retired.json" \
      -f "$DOTFILES/claude/merge.jq" "$settings" > "$claude_tmp"
  else
    printf '{}\n' | "$JQ" --slurpfile ours "$DOTFILES/claude/settings.json" \
      --slurpfile retired "$DOTFILES/claude/retired.json" \
      -f "$DOTFILES/claude/merge.jq" > "$claude_tmp"
  fi
  if [ -s "$settings" ] && cmp -s "$claude_tmp" <("$JQ" . "$settings"); then
    info "ok    $settings_label"
  elif [ -s "$settings" ]; then
    backup_copy "$settings" "claude/settings.json"
    atomic_write "$settings" "$claude_tmp"
    info "merge $settings_label (previous copy in ${BACKUP/#"$HOME"/\~}/$(dirname "$BACKUP_LAST_REL")/)"
  else
    atomic_write "$settings" "$claude_tmp"
    info "set   $settings_label"
  fi
fi

step "Codex settings"
# Merged rather than linked: config.toml also holds trusted project paths,
# plugins, MCP servers, and machine-specific state. Respects CODEX_HOME.
codex_config="$CODEX_DIR/config.toml"
codex_label="${codex_config/#"$HOME"/\~}"
if ! find_tomllib_python; then
  info "WARN  skipping $codex_label merge (python3 >= 3.11 with tomllib not found; leaving existing file unchanged)"
else
  codex_tmp="$(mktemp)"
  TMP_FILES+=("$codex_tmp")
  if [ -f "$codex_config" ]; then
    awk -f "$DOTFILES/codex/merge.awk" "$DOTFILES/codex/config.toml" "$codex_config" > "$codex_tmp"
  else
    awk -f "$DOTFILES/codex/merge.awk" "$DOTFILES/codex/config.toml" /dev/null > "$codex_tmp"
  fi
  if ! "$TOMLLIB_PYTHON" -c 'import sys, tomllib; tomllib.loads(open(sys.argv[1], "rb").read().decode("utf-8"))' "$codex_tmp" 2> /dev/null; then
    info "WARN  merged $codex_label failed TOML validation; leaving existing file unchanged"
  elif [ -f "$codex_config" ] && cmp -s "$codex_tmp" "$codex_config"; then
    info "ok    $codex_label"
  elif [ -s "$codex_config" ]; then
    backup_copy "$codex_config" "codex/config.toml"
    atomic_write "$codex_config" "$codex_tmp"
    info "merge $codex_label (previous copy in ${BACKUP/#"$HOME"/\~}/$(dirname "$BACKUP_LAST_REL")/)"
  else
    atomic_write "$codex_config" "$codex_tmp"
    info "set   $codex_label"
  fi
fi

step "Git hooks"
# Linked only once mise has installed the pinned betterleaks AND Git is >= 2.54
# (which introduced config-based [hook "..."] entries). On older Git (e.g.
# Debian 13's 2.47), config hooks are silently ignored, so warn instead of
# giving false confidence.
if ! git_version_at_least 2 54; then
  prune "$HOME/.gitconfig_betterleaks"
  git_ver="$(git --version 2> /dev/null || echo 'git not found')"
  info "WARN  ~/.gitconfig_betterleaks skipped (needs Git >= 2.54 for config hooks; found: $git_ver)"
elif PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH" mise --cd "$HOME" which betterleaks > /dev/null 2>&1; then
  link gitconfig_betterleaks "$HOME/.gitconfig_betterleaks"
elif [ -e "$HOME/.gitconfig_betterleaks" ] \
  && PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:$PATH" command -v betterleaks > /dev/null 2>&1; then
  info "WARN  ~/.gitconfig_betterleaks kept via fallback betterleaks (run 'mise install' for pinned 1.10.1)"
else
  prune "$HOME/.gitconfig_betterleaks"
  info "SKIP  ~/.gitconfig_betterleaks (run 'mise install' to install betterleaks, then re-run ./install.sh)"
fi
if [ "${DOTFILES_SKIP_LEFTHOOK_INSTALL:-0}" -eq 0 ] \
  && [ -d "$DOTFILES/.git/hooks" ] && [ -f "$DOTFILES/lefthook.yml" ] && [ -w "$DOTFILES/.git/hooks" ]; then
  if command -v lefthook > /dev/null 2>&1; then
    if (cd "$DOTFILES" && lefthook install > /dev/null 2>&1); then
      info "ok    dotfiles lefthook hooks"
    else
      info "WARN  lefthook install failed in $DOTFILES"
    fi
  else
    info "SKIP  dotfiles lefthook hooks (lefthook not installed)"
  fi
fi

if [ "$OS" = Darwin ]; then

  step "Keyboard and desktops"
  # F1-F4, F9 and F10 switch to desktops 1-6 (make seven in Mission Control),
  # F12 opens Mission Control and F7 the app's windows. Off: Spotlight (leaves
  # Cmd-Space for Raycast), Ctrl-Space for input sources and Ctrl-Left/Right
  # between desktops.
  # Columns: shortcut id, character, key code, modifiers, enabled.
  before="$(defaults export com.apple.symbolichotkeys - 2> /dev/null || true)"
  while read -r id char key mods on _; do
    defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add "$id" \
      "<dict><key>enabled</key><$on/><key>value</key><dict><key>parameters</key><array><integer>$char</integer><integer>$key</integer><integer>$mods</integer></array><key>type</key><string>standard</string></dict></dict>" 2> /dev/null || true
  done <<'KEYS'
118 65535 122 8388608 true    Desktop 1: F1
119 65535 120 8388608 true    Desktop 2: F2
120 65535 99  8388608 true    Desktop 3: F3
121 65535 118 8388608 true    Desktop 4: F4
122 65535 101 8388608 true    Desktop 5: F9
123 65535 109 8388608 true    Desktop 6: F10
32  65535 111 8388608 true    Mission Control: F12
34  65535 111 8519680 true    Mission Control, slow: Shift-F12
33  65535 98  8388608 true    Application windows: F7
35  65535 98  8519680 true    Application windows, slow: Shift-F7
64  65535 49  1048576 false   Show Spotlight search: Cmd-Space
60  32    49  262144  false   Previous input source: Ctrl-Space
61  32    49  786432  false   Next input source: Ctrl-Option-Space
79  65535 123 8650752 false   Move left a space: Ctrl-Left
80  65535 123 8781824 false   (Shift variant)
81  65535 124 8650752 false   Move right a space: Ctrl-Right
82  65535 124 8781824 false   (Shift variant)
KEYS
  keys=ok
  after="$(defaults export com.apple.symbolichotkeys - 2> /dev/null || true)"
  [ "$before" = "$after" ] || keys="set"
  # F1-F12 act as function keys; the media keys need fn.
  if [ "$(defaults read -g com.apple.keyboard.fnState 2> /dev/null || true)" != 1 ]; then
    defaults write -g com.apple.keyboard.fnState -bool true 2> /dev/null && keys="set" || true
  fi
  if [ "$keys" = set ]; then
    /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2> /dev/null || info "WARN  activateSettings failed (changes apply on next login)"
  fi
  info "$keys   keyboard shortcuts"

  # Raycast on Cmd-Space (Spotlight's shortcut is disabled above).
  raycast=ok
  if [ "$(defaults read com.raycast.macos raycastGlobalHotkey 2> /dev/null || true)" != "Command-49" ]; then
    raycast_running=0
    if pgrep -xq Raycast; then
      raycast_running=1
      killall Raycast 2> /dev/null || true
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -xq Raycast || break
        sleep 0.2
      done
    fi
    defaults write com.raycast.macos raycastGlobalHotkey -string "Command-49" 2> /dev/null || true
    if [ "$raycast_running" -eq 1 ]; then
      open -ga Raycast 2> /dev/null || true
    fi
    raycast="set"
  fi
  info "$raycast   Raycast hotkey"

  # Caps Lock as Control on every keyboard, persisted across logins.
  caps_label="com.local.capslock-control"
  caps_plist="$HOME/Library/LaunchAgents/$caps_label.plist"
  caps_content="$(cat <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.local.capslock-control</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/hidutil</string>
    <string>property</string>
    <string>--set</string>
    <string>{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x7000000E0}]}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
PLIST
)"
  caps=ok
  if [ ! -f "$caps_plist" ] || [ "$(cat "$caps_plist")" != "$caps_content" ]; then
    mkdir -p "$(dirname "$caps_plist")"
    printf '%s\n' "$caps_content" > "$caps_plist"
    launchctl bootout "gui/$(id -u)/$caps_label" 2> /dev/null || true
    if launchctl bootstrap "gui/$(id -u)" "$caps_plist" 2> /dev/null; then
      caps="set"
    else
      caps="warn"
      info "WARN  launchctl bootstrap failed for $caps_label (headless or no GUI session)"
    fi
  elif ! launchctl print "gui/$(id -u)/$caps_label" > /dev/null 2>&1; then
    if launchctl bootstrap "gui/$(id -u)" "$caps_plist" 2> /dev/null; then
      caps="set"
    else
      caps="warn"
      info "WARN  launchctl bootstrap failed for $caps_label (headless or no GUI session)"
    fi
  fi
  info "$caps   Caps Lock as Control"

  # Dock hidden; desktops keep their order, so each F-key stays on its desktop.
  dock=ok
  [ "$(defaults read com.apple.dock autohide 2> /dev/null || true)" = 1 ] || { defaults write com.apple.dock autohide -bool true 2> /dev/null && dock="set" || true; }
  [ "$(defaults read com.apple.dock mru-spaces 2> /dev/null || true)" = 0 ] || { defaults write com.apple.dock mru-spaces -bool false 2> /dev/null && dock="set" || true; }
  [ "$dock" = ok ] || killall Dock 2> /dev/null || true
  info "$dock   Dock"

  # Black desktop with nothing on it: no icons or widgets, clicking it doesn't
  # sweep the windows aside, and screenshots go to Downloads instead.
  desk=ok
  wm=com.apple.WindowManager
  [ "$(defaults read $wm StandardHideDesktopIcons 2> /dev/null || true)" = 1 ] || { defaults write $wm StandardHideDesktopIcons -bool true 2> /dev/null && desk="set" || true; }
  [ "$(defaults read $wm StandardHideWidgets 2> /dev/null || true)" = 1 ] || { defaults write $wm StandardHideWidgets -bool true 2> /dev/null && desk="set" || true; }
  [ "$(defaults read $wm EnableStandardClickToShowDesktop 2> /dev/null || true)" = 0 ] || { defaults write $wm EnableStandardClickToShowDesktop -bool false 2> /dev/null && desk="set" || true; }
  [ "$desk" = ok ] || killall WindowManager 2> /dev/null || true
  if [ "$(defaults read com.apple.screencapture location 2> /dev/null || true)" != "$HOME/Downloads" ]; then
    defaults write com.apple.screencapture location "$HOME/Downloads" 2> /dev/null || true
    killall SystemUIServer 2> /dev/null || true
    desk="set"
  fi
  # Sets the current desktop of each display; other desktops keep theirs.
  black="/System/Library/Desktop Pictures/Solid Colors/Black.png"
  if pics="$(osascript -e 'tell application "System Events" to get picture of every desktop' 2> /dev/null)"; then
    pics="${pics//"$black"/}"
    if [ -f "$black" ] && [ -n "${pics//, /}" ]; then
      if osascript -e "tell application \"System Events\" to tell every desktop to set picture to \"$black\"" > /dev/null 2>&1; then
        desk="set"
      else
        info "WARN  could not set desktop picture (System Events denied or headless)"
      fi
    fi
  fi
  info "$desk   Desktop"

  step "Login items"
  add_login_item "CodexBar"
  add_login_item "Raycast"
fi

if [ "$DO_MAIN" -eq 1 ] && [ "$OS" != Darwin ]; then
  info "--main is macOS only; skipping."
elif [ "$DO_MAIN" -eq 1 ]; then
  step "Main Mac"
  # Assign apps to Desktops 1-6 by looking up this Mac's Space UUIDs dynamically.
  # Bundle IDs in com.apple.spaces app-bindings must be lowercase.
  if [ -z "$JQ" ]; then
    info "SKIP  desktop app assignments (jq not found)"
  else
    spaces_json="$(defaults export com.apple.spaces - 2> /dev/null | plutil -convert json -o - - 2> /dev/null || echo '{}')"
    spaces=()
    while IFS= read -r uuid; do
      [ -n "$uuid" ] && spaces+=("$uuid")
    done < <(printf '%s\n' "$spaces_json" | "$JQ" -r '([(.SpacesDisplayConfiguration."Management Data".Monitors // [])[] | select(."Display Identifier" == "Main" and (.Spaces | type == "array"))] + [(.SpacesDisplayConfiguration."Management Data".Monitors // [])[] | select(.Spaces | type == "array")])[0].Spaces // [] | map(select(.type == 0) | .uuid) | .[]')

    if [ "${#spaces[@]}" -lt 6 ]; then
      info "SKIP  desktop app assignments (found ${#spaces[@]} desktops, need at least 6 in Mission Control)"
    else
      assigned=ok
      while IFS='|' read -r desk bundle _; do
        target="${spaces[$((desk - 1))]}"
        # shellcheck disable=SC2016
        current="$(printf '%s\n' "$spaces_json" | "$JQ" -r --arg id "$bundle" '."app-bindings"[$id] // ""')"
        if [ "$current" != "$target" ]; then
          defaults write com.apple.spaces app-bindings -dict-add "$bundle" "$target"
          assigned="set"
        fi
      done <<'MAIN_APPS'
1|com.microsoft.word|Microsoft Word
2|com.tinyspeck.slackmacgap|Slack
3|org.mozilla.firefox|Firefox
3|com.google.chrome|Google Chrome
4|com.superlogical.rex|Rex
5|md.obsidian|Obsidian
6|com.anthropic.claudefordesktop|Claude
MAIN_APPS
      [ "$assigned" = ok ] || killall Dock 2> /dev/null || true
      info "$assigned   desktop app assignments"
    fi
  fi

  # BetterSnapTool is a Mac App Store app used only on the main Mac.
  add_login_item "BetterSnapTool"
  for app in "Microsoft Word" "Slack" "Firefox" "Google Chrome" "Rex" "Obsidian" "Claude"; do
    add_login_item "$app"
  done
fi

if [ "$DO_EXTRAS" -eq 1 ]; then
  if [ "$PLATFORM" != debian ]; then
    step "tmux plugin manager"
    if [ -d "$HOME/.tmux/plugins/tpm" ]; then
      info "ok    ~/.tmux/plugins/tpm exists"
    else
      git clone --depth 1 https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
      info "cloned tpm - press prefix + I inside tmux to install plugins"
    fi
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
  current_shell="$(dscl . -read "/Users/$(id -un)" UserShell 2> /dev/null | sed 's/^UserShell: //' || true)"
  current_shell="${current_shell:-$SHELL}"
  if [ ! -x "$BREW_BASH" ]; then
    info "Homebrew bash not found; skipping."
  elif [ "$current_shell" = "$BREW_BASH" ]; then
    info "ok    already $BREW_BASH"
  elif [ ! -t 0 ]; then
    info "SKIP  login shell is $current_shell (non-interactive; run manually with sudo):"
    info "  echo '$BREW_BASH' | sudo tee -a /etc/shells"
    info "  chsh -s '$BREW_BASH'"
  else
    info "Switching login shell from $current_shell to $BREW_BASH (needs sudo)..."
    if ! grep -qxF "$BREW_BASH" /etc/shells; then
      printf '%s\n' "$BREW_BASH" | sudo tee -a /etc/shells > /dev/null
    fi
    sudo chsh -s "$BREW_BASH" "$(id -un)"
    # Update the current GUI login session so apps opened right after (Rex,
    # Ghostty) inherit Homebrew bash without waiting for a full log out.
    launchctl setenv SHELL "$BREW_BASH" 2> /dev/null || true
    info "set   login shell to $BREW_BASH (open a new terminal to use it)"
  fi
fi

if [ "$DO_EXTRAS" -eq 1 ]; then
  step "Hostname"
  if [ ! -t 0 ]; then
    info "SKIP  hostname prompt (non-interactive)"
  elif [ "$OS" = Linux ] && ! command -v hostnamectl > /dev/null 2>&1; then
    info "SKIP  hostnamectl not found"
  else
    cur_computer=""
    cur_local=""
    cur_host=""
    if [ "$OS" = Darwin ]; then
      cur_computer="$(scutil --get ComputerName 2> /dev/null || true)"
      cur_local="$(scutil --get LocalHostName 2> /dev/null || true)"
      cur_host="$(scutil --get HostName 2> /dev/null || true)"
      if [ -n "$cur_host" ] && [ "$cur_host" = "$cur_local" ] && [ "$cur_host" = "$cur_computer" ]; then
        info "Current: $cur_host"
      else
        info "Current: ComputerName=${cur_computer:-(unset)}, LocalHostName=${cur_local:-(unset)}, HostName=${cur_host:-(unset)}"
      fi
    else
      cur_host="$(hostnamectl --static 2> /dev/null || hostname)"
      info "Current: $cur_host"
    fi

    new_host=""
    while true; do
      printf '  New hostname (Enter to keep current): '
      if ! IFS= read -r new_host; then
        printf '\n'
        new_host=""
        break
      fi
      new_host="${new_host#"${new_host%%[![:space:]]*}"}"
      new_host="${new_host%"${new_host##*[![:space:]]}"}"
      [ -z "$new_host" ] && break
      if (( ${#new_host} <= 63 )) && [[ "$new_host" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]; then
        break
      fi
      info "Use 1-63 letters, numbers, and hyphens only (no leading/trailing hyphen)."
    done

    if [ -z "$new_host" ]; then
      info "ok    keeping current hostname"
    elif [ "$OS" = Darwin ]; then
      if [ "$new_host" = "$cur_computer" ] && [ "$new_host" = "$cur_local" ] && [ "$new_host" = "$cur_host" ]; then
        info "ok    already $new_host"
      else
        info "Setting ComputerName, LocalHostName and HostName to $new_host (needs sudo)..."
        sudo scutil --set ComputerName "$new_host"
        sudo scutil --set LocalHostName "$new_host"
        sudo scutil --set HostName "$new_host"
        info "set   hostname to $new_host"
      fi
    else
      if [ "$new_host" = "$cur_host" ]; then
        info "ok    already $new_host"
      else
        info "Setting hostname to $new_host..."
        as_root hostnamectl set-hostname "$new_host"
        info "set   hostname to $new_host"
      fi
    fi
  fi
fi

step "Done"
[ -n "$BACKUP" ] && [ -d "$BACKUP" ] && info "Replaced files are in ${BACKUP/#"$HOME"/\~}/"
case "$PLATFORM" in
  macos)
    cat <<'NEXT'
  Then:
    - mise install   (Ruby, Node, uv, Betterleaks, agent-browser, Firecrawl and Heroku from config/mise/config.toml)
    - ./install.sh   (re-run after `mise install` to enable the Betterleaks git hook)
    - firecrawl init   (signs in to Firecrawl and adds its skills to the agents)
    - plannotator   (installer with --skip-gemini --skip-opencode, then add its Claude Code plugin)
    - ./install.sh --all   (if not run yet: brew bundle, tpm, vim-plug, login shell, hostname)
NEXT
    # Apple preinstalls these on new Macs; they are the big ones.
    apps=""
    for app in GarageBand iMovie; do
      if [ -d "/Applications/$app.app" ]; then apps="$apps /Applications/$app.app"; fi
    done
    if [ -n "$apps" ]; then
      printf '    - Remove preinstalled apps you do not use (needs sudo):\n        sudo rm -rf%s\n' "$apps"
    fi
    ;;
  omarchy)
    cat <<'NEXT'
  Then:
    - mise install   (Ruby, Node, uv, Betterleaks, agent-browser, Firecrawl and Heroku from config/mise/config.toml)
    - ./install.sh   (re-run after `mise install` to enable the Betterleaks git hook)
    - Rex server: curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh && rex server install
    - firecrawl init   (signs in to Firecrawl and adds its skills to the agents)
    - plannotator   (installer with --skip-gemini --skip-opencode, then add its Claude Code plugin)
    - ./install.sh --all   (if not run yet: omarchy/packages, tpm, vim-plug, hostname)
    - hyprctl reload && hyprctl configerrors   (apply and validate Hyprland overrides)
NEXT
    ;;
  debian)
    cat <<'NEXT'
  Then:
    - Open a new shell (or `source ~/.bashrc`) to pick up mise-managed CLI tools
    - :PlugInstall in Vim, and fill in ~/.gitconfig_local
    - ./install.sh --all   (if not run yet: debian/packages, Rex, mise + tools, optional bundles, vim-plug, hostname)
    - Install coding agents (Claude Code, Codex, etc.) manually on VMs that need them
NEXT
    ;;
esac
