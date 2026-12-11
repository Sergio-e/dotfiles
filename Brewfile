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
brew "atuin"                    # shell history; config/atuin/config.toml
brew "shellcheck"               # shell script linter; lefthook.yml

# Search, files and text
brew "ripgrep"
brew "fd"
brew "fzf"                      # shell key bindings and the Vim plugin
brew "eza"                      # aliases: lls / l / la / lsd
brew "yazi"                     # terminal file manager; config/yazi + `y` wrapper in bashrc
brew "sevenzip"                 # Yazi archive previews and extraction
brew "bat"                      # also the MANPAGER
tap "deepanshumishraa/tap"
brew "deepanshumishraa/tap/leaf", trusted: true # reads Markdown, PDFs and web articles in the terminal
brew "jq"                       # also config/herdr/navigate.sh
brew "yq"                       # jq for YAML, TOML and XML
brew "ast-grep"                 # structural search; agents get its skill

# Terminal and multiplexers
brew "vim"
brew "tmux"                     # deprecated in favor of Rex; Overmind still needs it
brew "herdr"                    # agent workspaces; config/herdr
cask "ghostty"
cask "rex-app"
cask "font-fira-code-nerd-font" # Ghostty's font

# Git and review
brew "git"
brew "git-delta"                # gitconfig pager
brew "lazygit"
brew "gh"
brew "worktrunk"                # `wt`: create and find worktrees
brew "hunk"
brew "lefthook"

# Runtimes, processes and services
brew "mise"                     # Ruby, Node, Rust and uv; config/mise
brew "overmind"                 # runs Procfiles (bin/dev)
brew "lazydocker"
cask "docker-desktop"           # free while under 250 staff and US$10M revenue
brew "mkcert"                   # local HTTPS certificate for the add-in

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
cask "firefox"
cask "google-chrome"
cask "brave-browser"
cask "helium-browser"

# Apps
tap "anomalyco/tap"
cask "anomalyco/tap/hex"        # local voice dictation
cask "loom"
cask "microsoft-word", greedy: true
cask "drata-agent"
cask "windows-app"
cask "obsidian"
cask "protonvpn"
cask "raycast"                  # launcher and clipboard history
cask "slack"
cask "tailscale-app"
cask "tuple"
