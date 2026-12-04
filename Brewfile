# Brewfile - install with `brew bundle` from this directory.
#
# Everything here is either referenced by these dotfiles or deliberately
# kept. Anything else that happens to be installed on a given machine is
# left out, so `brew bundle cleanup` stays meaningful. Regenerate by hand,
# not with `brew bundle dump` - that pulls in every leaf and undoes the
# curation.

# Shell -----------------------------------------------------------------
# bash 5.x as the login shell. macOS still ships bash 3.2.
brew "bash"
brew "bash-completion@2"
brew "starship"             # prompt; config/starship.toml

# Core CLI --------------------------------------------------------------
brew "git"                  # newer than Xcode's, and gitconfig assumes it
brew "git-delta"            # gitconfig: core.pager = delta
brew "ripgrep"              # `rg`; vimrc grepprg + FZF_DEFAULT_COMMAND
brew "fzf"                  # bash_profile, and the vim fzf plugin
brew "zoxide"               # bash_profile: eval "$(zoxide init bash)"
brew "eza"                  # aliases: lls / l / la / lsd
brew "bat"                  # bash_profile: MANPAGER
brew "fd"
brew "sd"
brew "bottom"
brew "glow"

# Editor / terminal / multiplexer ---------------------------------------
brew "vim"                  # primary editor; ~/.vimrc -> vim/vimrc
brew "tmux"                 # tmux.conf, prefix C-s
brew "herdr"                # agent multiplexer; config/herdr
brew "jq"                   # config/herdr/navigate.sh
brew "lazydocker"
cask "ghostty"              # config/ghostty/config.ghostty
cask "font-fira-code-nerd-font"  # the font Ghostty uses

# Dev tooling -----------------------------------------------------------
brew "gh"
brew "lazygit"
brew "lefthook"
brew "mkcert"               # local HTTPS certificates
brew "nss"                  # lets mkcert's certificates work in Firefox
brew "openslide"            # bin/setup dependency
brew "opencode"
brew "heroku"               # deploys; gitconfig credential helper
brew "ffmpeg"               # agents: trim recordings, grab frames, make GIFs
brew "librsvg"              # agents: rsvg-convert turns SVG into PNG they can see

# Ruby / Rails ----------------------------------------------------------
brew "mise"                 # Ruby and Node; config/mise/config.toml
brew "overmind"             # bin/dev runs Procfile.dev

# Databases -------------------------------------------------------------
brew "postgresql@17"        # keg-only; bash_profile puts its bin on PATH
brew "pgvector"
brew "redis"

# Apps ------------------------------------------------------------------
cask "microsoft-word"
cask "drata-agent"
cask "codex"
cask "protonvpn"
cask "tailscale-app"
cask "windows-app"
