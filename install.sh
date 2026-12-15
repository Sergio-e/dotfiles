#!/usr/bin/env bash
#
# Set up these dotfiles on macOS, Omarchy (Arch), or Debian. Safe to re-run:
# every step checks for its own result first, and anything already in the
# right place is left alone.
#
#   ./install.sh            # link dotfiles, then print what else to do
#   ./install.sh --packages # install platform packages and fx
#   ./install.sh --brew     # macOS alias for --packages
#   ./install.sh --all      # --packages plus vim-plug, hostname, tpm (not Debian), login shell (macOS)
#   ./install.sh --main     # macOS: main Mac desktop assignments and login apps
#   ./install.sh --devbox   # Linux dev machine: everything under $HOME, no prompts, no sudo
#
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_REAL="$(cd "$DOTFILES" && pwd -P)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
if [ -d "$HOME/.dotfiles-backup" ]; then
  chmod 700 "$HOME/.dotfiles-backup"
fi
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
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
PI_DIR="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
REX_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/rex"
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
DO_DEVBOX=0

for arg in "$@"; do
  case "$arg" in
    --packages) DO_PACKAGES=1 ;;
    --brew)     DO_BREW_FLAG=1; [ "$OS" = Darwin ] && DO_PACKAGES=1 ;;
    --all)      DO_PACKAGES=1; DO_EXTRAS=1 ;;
    --main)     DO_MAIN=1 ;;
    --devbox)   DO_DEVBOX=1 ;;
    -h|--help)  sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)          echo "unknown option: $arg (try --help)" >&2; exit 1 ;;
  esac
done

# A dev machine keeps only $HOME across image rebuilds and installs at boot
# with nobody watching: no system packages, no sudo, no prompts. Its image
# owns the language runtimes.
if [ "$DO_DEVBOX" -eq 1 ]; then
  if [ "$#" -gt 1 ]; then
    echo "--devbox takes no other options" >&2
    exit 1
  elif [ "$PLATFORM" = macos ] || [ "$PLATFORM" = omarchy ]; then
    echo "--devbox is for Linux dev machines (this is $PLATFORM)" >&2
    exit 1
  fi
  PLATFORM="devbox"
  # Whatever checkout this was started from, mise must read only the home's
  # config: its shims pick tool versions by directory.
  cd "$HOME"
fi
# Devbox steps that failed (network, mostly): the rest still run, then exit 1.
failed=()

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

# ensure_mise: install mise into ~/.local/bin when missing (needs no root).
ensure_mise() {
  if command -v mise > /dev/null 2>&1 || [ -x "$HOME/.local/bin/mise" ]; then
    info "ok    mise installed"
  else
    info "installing mise..."
    # Bounded: a server that stalls must not hold an unattended boot forever.
    curl -fsSL --connect-timeout 30 --max-time 120 https://mise.run | timeout 1800 sh || return 1
  fi
  [[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$HOME/.local/bin:$PATH"
}

# Install Vercel's fx in its self-updating location, not the unrelated JSON CLI.
ensure_fx() {
  local bin="$HOME/.local/bin" fx_help installer=(bash)
  if [ -e "$bin/fx" ] || [ -L "$bin/fx" ]; then
    if [ -f "$bin/fx" ] && [ -x "$bin/fx" ] &&
      fx_help="$("$bin/fx" --help < /dev/null 2> /dev/null)" &&
      [[ "$fx_help" == *https://fx.sh/docs* ]]; then
      info "ok    fx installed"
      return 0
    fi
    printf '  Cannot install Vercel fx: %s already exists. Move it aside and re-run.\n' "$bin/fx" >&2
    return 1
  fi

  info "installing fx..."
  # Bound the install on unattended boots, including the binary download.
  [ "$PLATFORM" != devbox ] || installer=(timeout 300 bash)
  # The dotfiles already add this directory to PATH; don't let setup edit shell files.
  curl -fsSL --connect-timeout 30 --max-time 120 https://fx.sh/setup.sh |
    PATH="$bin:$PATH" FX_INSTALL_DIR="$bin" "${installer[@]}"
}

# ensure_vim_plug [note]: download vim-plug when missing.
ensure_vim_plug() {
  if [ -f "$HOME/.vim/autoload/plug.vim" ]; then
    info "ok    vim-plug installed"
  else
    # Downloaded beside it and renamed, so a cut transfer is never taken for
    # the file on the next run.
    local plug="$HOME/.vim/autoload/plug.vim"
    curl -fLo "$plug.part" --create-dirs --connect-timeout 30 --max-time 300 \
      https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim || return 1
    mv "$plug.part" "$plug"
    info "installed vim-plug${1:-}"
  fi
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
    local rel="${dst#"$HOME"/}"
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
  local dst="$1" target
  [ -L "$dst" ] || return 0
  target="$(readlink -f "$dst" 2> /dev/null || readlink "$dst")"
  if [[ "$target" == "$DOTFILES"/* || "$target" == "$DOTFILES_REAL"/* ]]; then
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
  prune "$file"
  if [ -f "$file" ] && grep -qsF -- "$line" "$file"; then
    info "ok    ${file/#"$HOME"/\~} sources ours"
  else
    mkdir -p "$(dirname "$file")"
    printf '\n# dotfiles\n%s\n' "$line" >> "$file"
    info "hook  ${file/#"$HOME"/\~}"
  fi
}

# link_agent_rules <file>: link agents/rules.md as an agent's global rules
# file, unless the machine already keeps rules of its own there.
link_agent_rules() {
  local file="$1"
  if { [ -L "$file" ] || [ -s "$file" ]; } && [ ! "$file" -ef "$DOTFILES/agents/rules.md" ]; then
    info "SKIP  ${file/#"$HOME"/\~} (has rules of its own; add agents/rules.md to it by hand)"
    return
  fi
  link agents/rules.md "$file"
}

# ensure_gitconfig: keep ~/.gitconfig machine-owned so `git config --global`
# never writes into the public dotfiles checkout. Shared defaults (which include
# ~/.gitconfig_betterleaks and ~/.gitconfig_local in order) live at
# ~/.gitconfig_dotfiles.
ensure_gitconfig() {
  local gc="$HOME/.gitconfig"
  if [ -L "$gc" ] && { [ "$gc" -ef "$DOTFILES/gitconfig" ] || [ ! -e "$gc" ]; }; then
    rm "$gc"
    info "prune ~/.gitconfig"
  fi
  link gitconfig "$HOME/.gitconfig_dotfiles"

  if [ -f "$gc" ] && grep -qsF -- "path = ~/.gitconfig_dotfiles" "$gc"; then
    info "ok    ~/.gitconfig"
    return
  fi

  local header
  header=$'# Machine-owned Git config. `git config --global` writes here instead of into\n# the dotfiles checkout.\n[include]\n  path = ~/.gitconfig_dotfiles'
  if [ -e "$gc" ]; then
    (umask 077 && mkdir -p "$BACKUP")
    cp -p "$gc" "$BACKUP/gitconfig"
    local tmp
    tmp="$(mktemp)"
    { printf '%s\n\n' "$header"; cat "$gc"; } > "$tmp"
    mv "$tmp" "$gc"
    info "update ~/.gitconfig (previous copy in ${BACKUP/#"$HOME"/\~}/gitconfig)"
  else
    printf '%s\n' "$header" > "$gc"
    info "set   ~/.gitconfig"
  fi
}

# ensure_rex_config: keep ${XDG_CONFIG_HOME:-$HOME/.config}/rex/init.lua
# machine-owned so local settings and tools (e.g. `leaf rex install`) never
# write into the dotfiles checkout. Tracked bindings live beside it at
# dotfiles.lua and are loaded via require("dotfiles").
ensure_rex_config() {
  local init="$REX_DIR/init.lua"
  local label="${init/#"$HOME"/\~}"
  prune "$init"
  if [ -L "$init" ] && [ ! -e "$init" ]; then
    rm "$init"
    info "prune $label"
  fi
  link config/rex/dotfiles.lua "$REX_DIR/dotfiles.lua"

  if [ -f "$init" ] && grep -qsE 'require[[:space:]]*\([[:space:]]*["'\'']dotfiles["'\''][[:space:]]*\)' "$init"; then
    info "ok    $label"
    return
  fi

  local header
  header=$'-- Machine-owned Rex config. Local settings and tools (e.g. `leaf rex install`)\n-- write here instead of into the dotfiles checkout.\nrequire("dotfiles")'
  if [ -e "$init" ]; then
    local rel
    if [[ "$init" == "$HOME"/* ]]; then
      rel="${init#"$HOME"/}"
    else
      rel="rex/init.lua"
    fi
    (umask 077 && mkdir -p "$(dirname "$BACKUP/$rel")")
    cp -p "$init" "$BACKUP/$rel"
    local tmp
    tmp="$(mktemp)"
    if [ ! -s "$init" ] || cmp -s "$init" "$DOTFILES/config/rex/dotfiles.lua"; then
      printf '%s\n' "$header" > "$tmp"
    else
      { printf '%s\n\n' "$header"; cat "$init"; } > "$tmp"
    fi
    mv "$tmp" "$init"
    info "update $label (previous copy in ${BACKUP/#"$HOME"/\~}/$rel)"
  else
    mkdir -p "$(dirname "$init")"
    printf '%s\n' "$header" > "$init"
    info "set   $label"
  fi
}

# ensure_mise_config <repo-relative source>: keep mise's global config out of
# the dotfiles checkout. `mise use -g` (which Omarchy's Install > Development
# runs) edits whichever file already lists the tool, through a symlink too, so
# the shared tools are copied to conf.d/dotfiles.toml, not linked, and
# refreshed on every run. ~/.config/mise/config.toml is the machine's own and
# wins over them.
ensure_mise_config() {
  local src="$DOTFILES/$1" config="$HOME/.config/mise/config.toml"
  local rel=".config/mise/conf.d/dotfiles.toml" tmp
  local shared="$HOME/$rel"

  # Before the old link goes, so the shared tools are never missing.
  if [ ! -L "$shared" ] && cmp -s "$src" "$shared"; then
    info "ok    ~/$rel"
  else
    mkdir -p "$(dirname "$shared")"
    if [ -f "$shared" ] && [ ! -L "$shared" ]; then
      (umask 077 && mkdir -p "$(dirname "$BACKUP/$rel")")
      cp -p "$shared" "$BACKUP/$rel"
      info "update ~/$rel (previous copy in ${BACKUP/#"$HOME"/\~}/$rel)"
    else
      info "copy  ~/$rel <- $1"
    fi
    tmp="$(mktemp "$shared.XXXXXX")"
    cat "$src" > "$tmp"
    chmod 644 "$tmp"
    mv -f "$tmp" "$shared"
  fi

  prune "$config"
  if [ -e "$config" ] || [ -L "$config" ]; then
    info "ok    ~/.config/mise/config.toml"
  else
    cat > "$config" <<'MISE'
# Machine-owned mise config: this machine's own tools and settings. They win
# over the shared ones in conf.d/dotfiles.toml, which install.sh overwrites.
MISE
    info "set   ~/.config/mise/config.toml"
  fi
}

# add_login_item <app name>: open /Applications/<app>.app at login (macOS).
login_items=""
login_items_loaded=0
add_login_item() {
  local app="$1"
  if [ "$login_items_loaded" -eq 0 ]; then
    login_items="$(osascript -e 'tell application "System Events" to get the name of every login item' 2> /dev/null || true)"
    login_items_loaded=1
  fi
  if [ ! -d "/Applications/$app.app" ]; then
    info "SKIP  $app at login (not installed)"
  elif [[ ", $login_items, " == *", $app, "* ]]; then
    info "ok    $app at login"
  else
    osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"/Applications/$app.app\", hidden:false}" > /dev/null
    login_items="${login_items:+$login_items, }$app"
    info "set   $app at login"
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
link config/fzf/fzfrc         "$HOME/.config/fzf/fzfrc"
link config/fzf/preview.sh    "$HOME/.config/fzf/preview.sh"
link config/fzf/copy.sh       "$HOME/.config/fzf/copy.sh"
# Link individual entries inside ~/.config/yazi so `ya pkg` keeps plugins/ and
# flavors/ local.
link config/yazi/yazi.toml    "$HOME/.config/yazi/yazi.toml"
link config/yazi/theme.toml   "$HOME/.config/yazi/theme.toml"
link config/yazi/keymap.toml  "$HOME/.config/yazi/keymap.toml"
link config/yazi/init.lua     "$HOME/.config/yazi/init.lua"
link config/yazi/package.toml "$HOME/.config/yazi/package.toml"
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
# One set of global rules, under the name each agent reads.
link_agent_rules "$CLAUDE_DIR/CLAUDE.md"
link_agent_rules "$CODEX_DIR/AGENTS.md"
link_agent_rules "$HOME/.gemini/GEMINI.md"
link_agent_rules "$PI_DIR/AGENTS.md"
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
    ensure_rex_config
    link config/herdr/config.toml "$HOME/.config/herdr/config.toml"
    link config/herdr/navigate.sh "$HOME/.config/herdr/navigate.sh"
    ensure_mise_config config/mise/config.toml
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
    ensure_rex_config
    link config/herdr/config.toml "$HOME/.config/herdr/config.toml"
    link config/herdr/navigate.sh "$HOME/.config/herdr/navigate.sh"
    ensure_mise_config config/mise/config.toml
    link omarchy/mise.toml        "$HOME/.config/mise/conf.d/omarchy.toml"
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
  debian|devbox)
    ensure_mise_config debian/mise.toml
    if [ "$PLATFORM" = devbox ]; then
      link debian/mise-devbox.toml "$HOME/.config/mise/conf.d/devbox.toml"
    else
      ensure_rex_config
      prune "$HOME/.config/mise/conf.d/devbox.toml"
    fi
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
elif [ "$PLATFORM" = devbox ]; then
  # Commented out: empty values would override an identity the machine sets
  # in /etc/gitconfig, and nobody is here to fill them in.
  cat > "$HOME/.gitconfig_local" <<'LOCAL'
[user]
#  name =
#  email =
LOCAL
  info "created ~/.gitconfig_local - fill in name and email unless the machine sets them"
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
  ensure_mise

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
  # Prebuilt Linux leaf dynamically links libasound (libasound2t64 on Debian 13+,
  # libasound2 on Debian 12). Resolve after refreshing APT lists if needed so
  # empty lists never fall back to the virtual libasound2 package on Debian 13+.
  # Yazi needs file(1) to match MIME rules and 7-Zip for archives.
  install_extra_apt() {
    local pkgs=(btop shellcheck file 7zip)
    if ! apt_installed libasound2t64 && ! apt_installed libasound2; then
      if ! apt-cache show libasound2t64 > /dev/null 2>&1 && [ "$APT_UPDATED" -eq 0 ]; then
        as_root apt-get update
        APT_UPDATED=1
      fi
      if apt-cache show libasound2t64 > /dev/null 2>&1; then
        pkgs+=(libasound2t64)
      else
        pkgs+=(libasound2)
      fi
    fi
    apt_install_missing "${pkgs[@]}"
  }
  if [ "$HOME/.config/mise/conf.d/extras.toml" -ef "$DOTFILES/debian/mise-extras.toml" ]; then
    install_extra_apt
    info "ok    extra CLI tools"
  elif [ ! -t 0 ]; then
    info "SKIP  extra CLI tools (non-interactive)"
  elif ask_yn "Install extra CLI tools (yazi, yq, leaf, ast-grep, lefthook, worktrunk, btop, shellcheck)?" N; then
    install_extra_apt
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

if [ "$PLATFORM" = devbox ]; then
  step "mise"
  ensure_mise || failed+=("mise")

  step "mise tools"
  # Only the tools these dotfiles name, into ~/.local/share/mise: a bare
  # `mise install` would also install whatever else the home's own mise
  # config asks for, a runtime included.
  devbox_tools=()
  while IFS= read -r tool; do
    devbox_tools+=("$tool")
  done < <(sed -n '/^\[tools\]/,/^\[[^t]/s/^\([A-Za-z0-9_-]\{1,\}\) *=.*/\1/p' \
    "$DOTFILES/debian/mise.toml" "$DOTFILES/debian/mise-devbox.toml")
  if ! command -v mise > /dev/null 2>&1; then
    info "SKIP  mise not found"
  elif [ "${#devbox_tools[@]}" -gt 0 ] && MISE_YES=1 mise install "${devbox_tools[@]}"; then
    info "ok    mise tools"
  else
    failed+=("mise install")
  fi
  # jq for the Claude Code settings merge below comes from mise here.
  PATH="$PATH:$HOME/.local/share/mise/shims"
fi

if [ "$PLATFORM" = devbox ]; then
  step "fx"
  ensure_fx || failed+=("fx")
elif [ "$DO_PACKAGES" -eq 1 ] && [ "$PLATFORM" != unknown ]; then
  step "fx"
  ensure_fx
fi

# Refresh jq lookup in case the steps above just installed it.
find_jq

step "Claude Code settings"
# Merged rather than linked: settings.json also holds private,
# machine-specific settings and hooks other tools add. Respects CLAUDE_CONFIG_DIR.
settings="$CLAUDE_DIR/settings.json"
settings_label="${settings/#"$HOME"/\~}"
if [ -z "$JQ" ]; then
  info "SKIP  jq not found"
else
  [ -s "$settings" ] || { mkdir -p "$(dirname "$settings")"; echo '{}' > "$settings"; }
  merged="$("$JQ" --slurpfile ours "$DOTFILES/claude/settings.json" \
    --slurpfile retired "$DOTFILES/claude/retired.json" \
    -f "$DOTFILES/claude/merge.jq" "$settings")"
  if [ "$merged" = "$("$JQ" . "$settings")" ]; then
    info "ok    $settings_label"
  else
    if [[ "$settings" == "$HOME"/* ]]; then
      settings_rel="${settings#"$HOME"/}"
    else
      settings_rel="claude/settings.json"
    fi
    (umask 077 && mkdir -p "$(dirname "$BACKUP/$settings_rel")")
    cp -p "$settings" "$BACKUP/$settings_rel"
    printf '%s\n' "$merged" > "$settings"
    info "merge $settings_label (previous copy in ${BACKUP/#"$HOME"/\~}/$(dirname "$settings_rel")/)"
  fi
fi

step "Codex settings"
# Merged rather than linked: config.toml also holds trusted project paths,
# plugins, MCP servers, and machine-specific state. Respects CODEX_HOME.
codex_config="$CODEX_DIR/config.toml"
codex_label="${codex_config/#"$HOME"/\~}"
codex_tmp="$(mktemp)"
if [ -f "$codex_config" ]; then
  awk -f "$DOTFILES/codex/merge.awk" "$DOTFILES/codex/config.toml" "$codex_config" > "$codex_tmp"
else
  awk -f "$DOTFILES/codex/merge.awk" "$DOTFILES/codex/config.toml" /dev/null > "$codex_tmp"
fi
if [ -f "$codex_config" ] && cmp -s "$codex_tmp" "$codex_config"; then
  info "ok    $codex_label"
else
  mkdir -p "$(dirname "$codex_config")"
  if [ -s "$codex_config" ]; then
    if [[ "$codex_config" == "$HOME"/* ]]; then
      codex_rel="${codex_config#"$HOME"/}"
    else
      codex_rel="codex/config.toml"
    fi
    (umask 077 && mkdir -p "$(dirname "$BACKUP/$codex_rel")")
    cp -p "$codex_config" "$BACKUP/$codex_rel"
    cat "$codex_tmp" > "$codex_config"
    info "merge $codex_label (previous copy in ${BACKUP/#"$HOME"/\~}/$(dirname "$codex_rel")/)"
  else
    cat "$codex_tmp" > "$codex_config"
    info "set   $codex_label"
  fi
fi
rm -f "$codex_tmp"

step "Git hooks"
# Linked only once betterleaks is installed AND Git is >= 2.54 (which introduced
# config-based [hook "..."] entries). On older Git (e.g. Debian 13's 2.47),
# config hooks are silently ignored, so warn instead of giving false confidence.
if ! git_version_at_least 2 54; then
  prune "$HOME/.gitconfig_betterleaks"
  git_ver="$(git --version 2> /dev/null || echo 'git not found')"
  info "WARN  ~/.gitconfig_betterleaks skipped (needs Git >= 2.54 for config hooks; found: $git_ver)"
elif PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:$PATH" command -v betterleaks > /dev/null 2>&1; then
  link gitconfig_betterleaks "$HOME/.gitconfig_betterleaks"
else
  prune "$HOME/.gitconfig_betterleaks"
  info "SKIP  ~/.gitconfig_betterleaks (run 'mise install' to install betterleaks, then re-run ./install.sh)"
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
  ensure_vim_plug " - run :PlugInstall in vim"
fi

if [ "$DO_PACKAGES" -eq 1 ]; then
  step "Yazi packages"
  if PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:$PATH" command -v ya > /dev/null 2>&1; then
    # --discard: package.toml pins a hash per plugin, so after a pin changes
    # (an upgrade pulled from another machine) a plain install refuses to
    # replace the older copy already here and exits 1.
    PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:$PATH" ya pkg install --discard
  else
    info "SKIP  ya not found"
  fi
fi

if [ "$PLATFORM" = devbox ]; then
  step "Vim plugins"
  if ! command -v vim > /dev/null 2>&1; then
    info "SKIP  vim not found"
  elif ! ensure_vim_plug; then
    failed+=("vim-plug")
  else
    # A clone cut short (the machine stopped mid-install) leaves a folder
    # holding only a .git with no commit, which PlugInstall reports but never
    # repairs: remove it so it is cloned again. A folder with any file of its
    # own is never touched.
    for plugin in "$HOME"/.vim/plugged/*/; do
      [ -e "$plugin.git" ] || continue
      [ -z "$(find "$plugin" -mindepth 1 -maxdepth 1 ! -name .git -print -quit)" ] || continue
      git --git-dir="$plugin.git" rev-parse --verify -q HEAD > /dev/null 2>&1 || rm -rf "$plugin"
    done
    # Installs what vimrc lists and is missing. Fails if vim-plug marks a
    # plugin as failed (x) or one is still missing afterwards. -N: with -u,
    # Vim would read vimrc in compatible mode.
    if vim -N -es -u "$HOME/.vimrc" -i NONE -c 'PlugInstall --sync' \
      -c 'if search("^x ", "nw") || len(filter(values(g:plugs), "!isdirectory(v:val.dir)")) | cquit | endif' \
      -c 'qa' < /dev/null > /dev/null; then
      info "ok    Vim plugins"
    else
      failed+=("Vim plugins")
    fi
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
      "<dict><key>enabled</key><$on/><key>value</key><dict><key>parameters</key><array><integer>$char</integer><integer>$key</integer><integer>$mods</integer></array><key>type</key><string>standard</string></dict></dict>"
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
  [ "$before" = "$(defaults export com.apple.symbolichotkeys -)" ] || keys="set"
  # F1-F12 act as function keys; the media keys need fn.
  if [ "$(defaults read -g com.apple.keyboard.fnState 2> /dev/null)" != 1 ]; then
    defaults write -g com.apple.keyboard.fnState -bool true
    keys="set"
  fi
  if [ "$keys" = set ]; then
    /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
  fi
  info "$keys   keyboard shortcuts"

  # Raycast on Cmd-Space (Spotlight's shortcut is disabled above).
  raycast=ok
  if [ "$(defaults read com.raycast.macos raycastGlobalHotkey 2> /dev/null)" != "Command-49" ]; then
    raycast_running=0
    if pgrep -xq Raycast; then
      raycast_running=1
      killall Raycast 2> /dev/null || true
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -xq Raycast || break
        sleep 0.2
      done
    fi
    defaults write com.raycast.macos raycastGlobalHotkey -string "Command-49"
    if [ "$raycast_running" -eq 1 ]; then
      open -ga Raycast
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
    launchctl bootstrap "gui/$(id -u)" "$caps_plist"
    caps="set"
  elif ! launchctl print "gui/$(id -u)/$caps_label" > /dev/null 2>&1; then
    launchctl bootstrap "gui/$(id -u)" "$caps_plist"
    caps="set"
  fi
  info "$caps   Caps Lock as Control"

  # Dock hidden; desktops keep their order, so each F-key stays on its desktop.
  dock=ok
  [ "$(defaults read com.apple.dock autohide 2> /dev/null)" = 1 ] || { defaults write com.apple.dock autohide -bool true; dock="set"; }
  [ "$(defaults read com.apple.dock mru-spaces 2> /dev/null)" = 0 ] || { defaults write com.apple.dock mru-spaces -bool false; dock="set"; }
  [ "$dock" = ok ] || killall Dock
  info "$dock   Dock"

  # Black desktop with nothing on it: no icons or widgets, clicking it doesn't
  # sweep the windows aside, and screenshots go to Downloads instead.
  desk=ok
  wm=com.apple.WindowManager
  [ "$(defaults read $wm StandardHideDesktopIcons 2> /dev/null)" = 1 ] || { defaults write $wm StandardHideDesktopIcons -bool true; desk="set"; }
  [ "$(defaults read $wm StandardHideWidgets 2> /dev/null)" = 1 ] || { defaults write $wm StandardHideWidgets -bool true; desk="set"; }
  [ "$(defaults read $wm EnableStandardClickToShowDesktop 2> /dev/null)" = 0 ] || { defaults write $wm EnableStandardClickToShowDesktop -bool false; desk="set"; }
  [ "$desk" = ok ] || killall WindowManager
  if [ "$(defaults read com.apple.screencapture location 2> /dev/null)" != "$HOME/Downloads" ]; then
    defaults write com.apple.screencapture location "$HOME/Downloads"
    killall SystemUIServer
    desk="set"
  fi
  # Sets the current desktop of each display; other desktops keep theirs.
  black="/System/Library/Desktop Pictures/Solid Colors/Black.png"
  pics="$(osascript -e 'tell application "System Events" to get picture of every desktop' 2> /dev/null || true)"
  pics="${pics//"$black"/}"
  if [ -f "$black" ] && [ -n "${pics//, /}" ]; then
    osascript -e "tell application \"System Events\" to tell every desktop to set picture to \"$black\"" > /dev/null
    desk="set"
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
      [ "$assigned" = ok ] || killall Dock
      info "$assigned   desktop app assignments"
    fi
  fi

  # BetterSnapTool is a Mac App Store app used only on the main Mac.
  add_login_item "BetterSnapTool"
  for app in "Microsoft Word" "Slack" "Firefox" "Google Chrome" "Rex" "Obsidian" "Claude"; do
    add_login_item "$app"
  done
fi

step "Done"
[ -d "$BACKUP" ] && info "Replaced files are in ${BACKUP/#"$HOME"/\~}/"
case "$PLATFORM" in
  macos)
    cat <<'NEXT'
  Then:
    - mise install   (Ruby, Node, uv, Betterleaks, agent-browser, Firecrawl, Heroku and Pi from config/mise/config.toml)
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
    - Install other coding agents (Claude Code, Codex, etc.) manually on VMs that need them
NEXT
    ;;
  devbox)
    cat <<'NEXT'
  Then:
    - Open a new shell (or `source ~/.bashrc`)
    - devbox-update   (later: pull the dotfiles and run this again)
NEXT
    ;;
esac

if [ "${#failed[@]}" -gt 0 ]; then
  printf '\n  FAILED: %s\n  Run it again: finished steps are skipped.\n' "$(IFS=,; printf '%s' "${failed[*]}")" >&2
  exit 1
fi
