#!/usr/bin/env bash
#
# Set up these dotfiles on macOS or Omarchy (Arch). Safe to re-run: every
# step checks for its own result first, and anything already in the right
# place is left alone.
#
#   ./install.sh            # link dotfiles, then print what else to do
#   ./install.sh --brew     # macOS: also run `brew bundle install`
#   ./install.sh --all      # --brew plus tpm, vim-plug, login shell, and hostname
#   ./install.sh --main     # macOS: main Mac desktop assignments and login apps
#
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
OS="$(uname -s)"
DO_BREW=0
DO_EXTRAS=0
DO_MAIN=0

for arg in "$@"; do
  case "$arg" in
    --brew) DO_BREW=1 ;;
    --all)  DO_BREW=1; DO_EXTRAS=1 ;;
    --main) DO_MAIN=1 ;;
    -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

  # Move anything real out of the way rather than destroying it, under its
  # path from home: two config.toml files must not land on one name. A
  # symlink that points somewhere else is replaced without ceremony.
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    local rel="${dst#"$HOME"/}"
    mkdir -p "$(dirname "$BACKUP/$rel")"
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
link gitconfig                "$HOME/.gitconfig"
link gitignore                "$HOME/.gitignore"
link vim/vimrc                "$HOME/.vimrc"
link config/atuin/config.toml "$HOME/.config/atuin/config.toml"
link config/herdr/config.toml "$HOME/.config/herdr/config.toml"
link config/herdr/navigate.sh "$HOME/.config/herdr/navigate.sh"
link config/starship.toml    "$HOME/.config/starship.toml"
link config/bat/config        "$HOME/.config/bat/config"
prune "$HOME/.fzf.bash"
prune "$HOME/.git_template"
prune "$HOME/.config/tmuxinator/dotfiles.yml"
prune "$HOME/.config/tmuxinator/rails.yml"

# Homebrew reads brew.env from here (XDG_CONFIG_HOME/homebrew when that is set).
BREW_CONFIG="${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/homebrew}"
BREW_CONFIG="${BREW_CONFIG:-$HOME/.homebrew}"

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
      link "agents/skills/$skill" "$HOME/.gemini/config/skills/$skill"
    done
    link tmux.conf            "$HOME/.tmux.conf"
    link config/mise/config.toml "$HOME/.config/mise/config.toml"
    link config/ghostty/config.ghostty "$HOME/.config/ghostty/config.ghostty"
    prune "$HOME/.bash_prompt"
    prune "$HOME/.config/nvim"
    prune "$HOME/.config/alacritty/alacritty.toml"
    ;;
  Linux)
    # Omarchy owns the shell rc and the tmux config, so beyond the shared
    # links above only the desktop config is linked; ours are sourced from
    # the end of Omarchy's files.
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
    [ -s "$settings" ] || { mkdir -p "$(dirname "$settings")"; echo '{}' > "$settings"; }
    merged="$(/usr/bin/jq --slurpfile ours "$DOTFILES/claude/settings.json" \
      --slurpfile retired "$DOTFILES/claude/retired.json" \
      -f "$DOTFILES/claude/merge.jq" "$settings")"
    if [ "$merged" = "$(/usr/bin/jq . "$settings")" ]; then
      info "ok    ~/.claude/settings.json"
    else
      mkdir -p "$BACKUP/.claude"
      cp "$settings" "$BACKUP/.claude/settings.json"
      printf '%s\n' "$merged" > "$settings"
      info "merge ~/.claude/settings.json (previous copy in ${BACKUP/#"$HOME"/\~}/.claude/)"
    fi
  fi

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

if [ "$DO_BREW" -eq 1 ] && [ "$OS" != Darwin ]; then
  info "--brew is macOS only; skipping."
elif [ "$DO_BREW" -eq 1 ]; then
  step "Homebrew packages"
  if ! command -v brew > /dev/null 2>&1; then
    info "Homebrew not installed. See https://brew.sh, then re-run."
  else
    brew bundle install --file="$DOTFILES/Brewfile"
  fi
fi

if [ "$OS" = Darwin ]; then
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
  if [ ! -x /usr/bin/jq ]; then
    info "SKIP  desktop app assignments (/usr/bin/jq not found)"
  else
    spaces_json="$(defaults export com.apple.spaces - 2> /dev/null | plutil -convert json -o - - 2> /dev/null || echo '{}')"
    spaces=()
    while IFS= read -r uuid; do
      [ -n "$uuid" ] && spaces+=("$uuid")
    done < <(printf '%s\n' "$spaces_json" | /usr/bin/jq -r '([(.SpacesDisplayConfiguration."Management Data".Monitors // [])[] | select(."Display Identifier" == "Main" and (.Spaces | type == "array"))] + [(.SpacesDisplayConfiguration."Management Data".Monitors // [])[] | select(.Spaces | type == "array")])[0].Spaces // [] | map(select(.type == 0) | .uuid) | .[]')

    if [ "${#spaces[@]}" -lt 6 ]; then
      info "SKIP  desktop app assignments (found ${#spaces[@]} desktops, need at least 6 in Mission Control)"
    else
      assigned=ok
      while IFS='|' read -r desk bundle _; do
        target="${spaces[$((desk - 1))]}"
        current="$(printf '%s\n' "$spaces_json" | /usr/bin/jq -r --arg id "$bundle" '."app-bindings"[$id] // ""')"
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
        info "Setting hostname to $new_host (needs sudo)..."
        sudo hostnamectl set-hostname "$new_host"
        info "set   hostname to $new_host"
      fi
    fi
  fi
fi

step "Done"
[ -d "$BACKUP" ] && info "Replaced files are in ${BACKUP/#"$HOME"/\~}/"
case "$OS" in
  Darwin)
    cat <<'NEXT'
  Then:
    - mise install   (Ruby, Node, uv, agent-browser, Firecrawl and Heroku from config/mise/config.toml)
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
  Linux) cat <<'NEXT' ;;
  Not handled here, by design. Omarchy does not ship these:
    - omarchy-pkg-add vim git-delta atuin   (vimrc, gitconfig pager, shell history)
    - herdr   (config/herdr is linked; install from https://herdr.dev)
NEXT
esac
