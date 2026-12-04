# baseline: every Mac.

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

# Runtimes and processes
brew "mise"                     # Ruby, Node, Rust and uv; config/mise
brew "overmind"                 # runs Procfiles (bin/dev)
brew "lazydocker"               # Docker Desktop comes from Docker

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

# Agent clients
cask "claude-code@latest"       # upgrades itself through brew
cask "codex"
brew "opencode"

# Browsers
cask "firefox"                  # daily
cask "google-chrome"            # testing
cask "brave-browser"            # testing
