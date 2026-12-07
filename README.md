# Dotfiles

My macOS and [Omarchy](https://omarchy.org) setup for terminal work with coding agents.

## New Mac

Install [Homebrew](https://brew.sh), then:

```sh
eval "$(/opt/homebrew/bin/brew shellenv)"
git clone https://github.com/Sergio-e/dotfiles.git ~/code/dotfiles
cd ~/code/dotfiles
./install.sh --all
mise install
```

`./install.sh --all` asks for the machine's hostname and prompts for your password to set it and switch the login shell to Homebrew Bash.
Open a new terminal and install the plugins: `C-s I` in tmux, `:PlugInstall` in Vim. Then:

- Git name and email in `~/.gitconfig_local`
- `firecrawl init`: signs in to Firecrawl and adds its skills to the agents
- A [Secretive](https://github.com/maxgoedjen/secretive) key for GitHub
- [Plannotator](https://plannotator.ai): run the installer (`--skip-gemini --skip-opencode`), then add its Claude Code plugin
- Seven desktops in Mission Control; F1–F4, F9 and F10 jump to the first six
- Main Mac only: install BetterSnapTool from the App Store, then run `./install.sh --main` (assigns apps to desktops 1–6 and opens them at login)
- Raycast on ⌘Space (Spotlight's shortcut is already disabled)

Re-running is safe; replaced files go to `~/.dotfiles-backup/`.

## Omarchy

Same clone, then:

```sh
./install.sh --all
omarchy-pkg-add vim git-delta
```

Plus [herdr](https://herdr.dev).

## Tools

- **Shell:** [Bash](https://www.gnu.org/software/bash/), [bash-completion](https://github.com/scop/bash-completion), [Starship](https://starship.rs), [zoxide](https://github.com/ajeetdsouza/zoxide), [ShellCheck](https://www.shellcheck.net)
- **Search and files:** [ripgrep](https://github.com/BurntSushi/ripgrep), [fd](https://github.com/sharkdp/fd), [fzf](https://github.com/junegunn/fzf), [eza](https://github.com/eza-community/eza), [bat](https://github.com/sharkdp/bat), [glow](https://github.com/charmbracelet/glow), [jq](https://jqlang.github.io/jq/), [yq](https://mikefarah.gitbook.io/yq/), [ast-grep](https://ast-grep.github.io)
- **Terminal:** [Vim](https://github.com/vim/vim), [tmux](https://github.com/tmux/tmux), [herdr](https://herdr.dev), [Ghostty](https://ghostty.org), [Fira Code Nerd Font](https://github.com/ryanoasis/nerd-fonts)
- **Git:** [git](https://git-scm.com), [Delta](https://github.com/dandavison/delta), [lazygit](https://github.com/jesseduffield/lazygit), [GitHub CLI](https://cli.github.com), [Worktrunk](https://worktrunk.dev), [Hunk](https://hunk.dev), [Betterleaks](https://betterleaks.com), [Lefthook](https://github.com/evilmartians/lefthook)
- **Runtimes and services:** [mise](https://mise.jdx.dev), [Overmind](https://github.com/DarthSim/overmind), [Docker Desktop](https://www.docker.com/products/docker-desktop), [lazydocker](https://github.com/jesseduffield/lazydocker), [mkcert](https://github.com/FiloSottile/mkcert), [Heroku CLI](https://devcenter.heroku.com/articles/heroku-cli)
- **Databases:** [PostgreSQL 19](https://www.postgresql.org), [pgvector](https://github.com/pgvector/pgvector), [Redis](https://redis.io)
- **Documents and media:** [Poppler](https://poppler.freedesktop.org), [Pandoc](https://pandoc.org), [resvg](https://github.com/linebender/resvg), [FFmpeg](https://ffmpeg.org)
- **System:** [btop](https://github.com/aristocratos/btop), [Secretive](https://github.com/maxgoedjen/secretive)
- **Agents:** [Claude Code](https://claude.com/product/claude-code), [Codex](https://github.com/openai/codex), [Antigravity CLI](https://antigravity.google/product/antigravity-cli), [OpenCode](https://opencode.ai), [Claude](https://claude.com/download), [ChatGPT](https://chatgpt.com), [CodexBar](https://codexbar.app), [agent-browser](https://agent-browser.dev), [Firecrawl](https://www.firecrawl.dev), [Plannotator](https://plannotator.ai)
- **Browsers:** [Firefox](https://www.mozilla.org/firefox/), [Chrome](https://www.google.com/chrome/), [Brave](https://brave.com)
- **Apps:** [Loom](https://www.loom.com), [Word](https://www.microsoft.com/en-US/microsoft-365/word), [Drata Agent](https://drata.com), [Windows App](https://aka.ms/WindowsApp), [Obsidian](https://obsidian.md), [Proton VPN](https://protonvpn.com), [Raycast](https://www.raycast.com), [Slack](https://slack.com), [Tailscale](https://tailscale.com), [Tuple](https://tuple.app)

## Updating

```sh
cd ~/code/dotfiles && git pull && ./install.sh --brew
brew bundle upgrade --file=Brewfile
brew bundle cleanup --file=Brewfile   # --force removes
plannotator update
```
