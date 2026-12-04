# Brewfile - macOS packages. Install with ./install.sh --brew, or:
#
#   brew bundle install --file="$HOME/code/dotfiles/Brewfile"
#   brew bundle cleanup --file="$HOME/code/dotfiles/Brewfile"  # lists; --force removes
#   brew bundle upgrade --file="$HOME/code/dotfiles/Brewfile"  # also updates the greedy casks
#
# Curated by hand, not with `brew bundle dump`. Anything not listed here is
# what cleanup removes.

# Shell
brew "bash"                     # login shell; macOS still ships bash 3.2
brew "bash-completion@2"
brew "starship"                 # prompt; config/starship.toml
brew "zoxide"

# Search, files and text
brew "ripgrep"
brew "fd"
brew "fzf"                      # shell key bindings and the Vim plugin
brew "eza"                      # aliases: lls / l / la / lsd
brew "bat"                      # also the MANPAGER
brew "jq"                       # also config/herdr/navigate.sh
brew "ast-grep"                 # structural search; agents get its skill

# Terminal and multiplexers
brew "vim"
brew "tmux"                     # Overmind needs it; bin/tat; fallback
brew "herdr"                    # agent workspaces; config/herdr
cask "ghostty"                  # config/ghostty
cask "font-fira-code-nerd-font" # Ghostty's font

# Git and review
brew "git"
brew "git-delta"                # gitconfig pager
brew "lazygit"
brew "gh"
brew "worktrunk"                # `wt`: create and find worktrees
brew "hunk"                     # interactive review
brew "betterleaks"              # staged-secrets hook in gitconfig_macos
brew "lefthook"

# Runtimes, processes and services
brew "mise"                     # Ruby, Node, Rust and uv; config/mise
brew "overmind"                 # runs Procfiles (bin/dev)
brew "lazydocker"               # terminal UI for Docker
cask "docker-desktop"           # free while under 250 staff and US$10M revenue; else Colima
brew "mkcert"                   # local HTTPS certificate for the add-in
brew "heroku"                   # deploys; gitconfig credential helper

# The existing host's PostgreSQL 17, pgvector (pinned at 0.8.1, the last build
# for 17) and Redis. Listed only where PostgreSQL 17 is already installed, so
# cleanup keeps them there and a new Mac never gets them. New test stacks run
# PostgreSQL 15 with pgvector in Compose, matching CI.
if File.directory?("/opt/homebrew/opt/postgresql@17")
  brew "postgresql@17"          # keg-only; bash_profile adds its bin
  brew "pgvector"
  brew "redis"
end

# Documents and media
brew "ffmpeg"
brew "poppler"                  # pdftotext, pdftoppm; Claude Code reads PDF pages with it
brew "pandoc"                   # Office documents
brew "resvg"                    # SVG to PNG; sips covers ordinary images

# Diagnostics
brew "btop"

# Keys and permissions
brew "pam-reattach"             # Touch ID sudo inside tmux; /etc/pam.d/sudo_local
cask "secretive"                # GitHub SSH key in the Secure Enclave

# Agents
cask "claude-code@latest"       # upgrades itself through brew
cask "codex"
brew "opencode"
cask "claude"
cask "chatgpt"                  # Codex's MCP bridge needs it

# Browsers
cask "firefox"                  # daily
cask "google-chrome"            # testing
cask "brave-browser"            # testing

# Apps
cask "loom"
cask "microsoft-word", greedy: true  # its own updater doesn't run; `brew bundle upgrade` updates it
cask "drata-agent"
cask "windows-app"
cask "protonvpn"
cask "slack"
cask "tailscale-app", greedy: true   # same as Word
cask "tuple"

# App Store apps. On a new Mac, sign in to the App Store, then run
# `sudo mas install 402592703` if brew bundle cannot (mas installs as root).
brew "mas"
mas "Time Out", id: 402592703   # break reminders; opens at login only if you turn that on
