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

# Databases
brew "postgresql@19"            # keg-only; bash_profile adds its bin
brew "pgvector"
brew "redis"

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
cask "antigravity-cli"          # `agy`; updates through brew upgrade
brew "opencode"
cask "claude"
cask "chatgpt"                  # Codex's MCP bridge needs it
cask "codexbar"                 # menu bar usage limits: Claude, Codex, Antigravity

# Browsers
cask "firefox"                  # daily
cask "google-chrome"            # testing
cask "brave-browser"            # testing

# Apps
cask "loom"
cask "microsoft-word", greedy: true  # its own updater doesn't run; `brew bundle upgrade` updates it
cask "drata-agent"
cask "windows-app"
cask "obsidian"
cask "protonvpn"
cask "slack"
cask "tailscale-app", greedy: true   # same as Word
cask "tuple"
