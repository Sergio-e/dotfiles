# Dotfiles

My macOS, [Omarchy](https://omarchy.org), and Debian VM setup for terminal work with coding agents.

## New Mac

Install [Homebrew](https://brew.sh), then:

```sh
eval "$(/opt/homebrew/bin/brew shellenv)"
git clone https://github.com/Sergio-e/dotfiles.git ~/code/dotfiles
cd ~/code/dotfiles
./install.sh --all
mise install
./install.sh
```

`--all` asks for a hostname and your password.

Then, in a new terminal:

1. Plugins: `C-s I` in tmux, `:PlugInstall` in Vim
2. Git name and email in `~/.gitconfig_local`
3. `firecrawl init`
4. A [Secretive](https://github.com/maxgoedjen/secretive) key for GitHub
5. [Plannotator](https://plannotator.ai) installer (`--skip-gemini --skip-opencode`), then its Claude Code plugin
6. Seven desktops in Mission Control
7. Main Mac only: BetterSnapTool from the App Store, then `./install.sh --main`

Safe to re-run; backups go to `~/.dotfiles-backup/`.

## Omarchy

Same clone, then:

```sh
./install.sh --all
mise install
./install.sh
```

`--all` installs the packages in [`omarchy/packages`](omarchy/packages) and asks for a hostname and your password.

Then, in a new terminal:

1. Plugins: `C-s I` in tmux, `:PlugInstall` in Vim
2. Git name and email in `~/.gitconfig_local`
3. [Rex](https://www.superlogical.com/rex) server: `curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh`, then `rex server install`
4. `firecrawl init`
5. [Plannotator](https://plannotator.ai) installer (`--skip-gemini --skip-opencode`), then its Claude Code plugin
6. `hyprctl reload && hyprctl configerrors`

## Debian VMs

Same clone, then:

```sh
./install.sh --all
```

`--all` installs the core OS packages in [`debian/packages`](debian/packages), [Rex](https://www.superlogical.com/rex), and [mise](https://mise.jdx.dev), prompts for optional bundles, and runs `mise install` (installing the essential CLI tools in [`debian/mise.toml`](debian/mise.toml) plus any enabled bundles):

- **Rex user service** (`rex server install`)
- **Global runtimes & native build deps** (Ruby, Node, `uv`, and `apt` compile headers)
- **Extra CLI tools** (`yazi`, `yq`, `leaf`, `ast-grep`, `lefthook`, `worktrunk`, `btop`, `shellcheck`)
- **Claude Code sandbox deps** (`bubblewrap`, `socat`)

Debian VMs use Rex only (no `tmux`, `tpm`, or `herdr`) and leave coding agents other than fx to manual install when needed.

Then, in a new terminal:

1. Plugins: `:PlugInstall` in Vim
2. Git name and email in `~/.gitconfig_local`
3. Install other coding agents manually on VMs that need them

## Dev machines

For Debian-based containers or VMs where only `$HOME` survives a rebuild of the image, and the image provides git, curl, Vim and the language runtimes. Same clone, then at boot:

```sh
~/code/dotfiles/install.sh --devbox < /dev/null
```

No prompts, no sudo, no system packages. It links the dotfiles, puts [mise](https://mise.jdx.dev) in `~/.local/bin`, installs the CLI tools in [`debian/mise.toml`](debian/mise.toml) and the Vim plugins. [`debian/mise-devbox.toml`](debian/mise-devbox.toml) keeps mise away from the image's Ruby and other runtimes. It exits 1 if a download failed; run it again.

Then, once: Git name and email in `~/.gitconfig_local`, unless the machine sets them.

## Tools

On macOS, Omarchy, and Debian, `./install.sh --packages` (also `--all`) installs [Vercel's fx coding agent](https://github.com/vercel-labs/fx) into `~/.local/bin`. `--devbox` installs it there too. Open a new shell, then run `fx` to sign in. fx manages its own updates.

- **Shell:** [Bash](https://www.gnu.org/software/bash/), [bash-completion](https://github.com/scop/bash-completion), [Starship](https://starship.rs), [zoxide](https://github.com/ajeetdsouza/zoxide), [Atuin](https://atuin.sh), [ShellCheck](https://www.shellcheck.net)
- **Search and files:** [ripgrep](https://github.com/BurntSushi/ripgrep), [fd](https://github.com/sharkdp/fd), [fzf](https://github.com/junegunn/fzf), [eza](https://github.com/eza-community/eza), [Yazi](https://yazi-rs.github.io), [7-Zip](https://www.7-zip.org), [bat](https://github.com/sharkdp/bat), [leaf](https://github.com/DeepanshuMishraa/leaf), [jq](https://jqlang.github.io/jq/), [yq](https://mikefarah.gitbook.io/yq/), [ast-grep](https://ast-grep.github.io)
- **Terminal:** [Vim](https://github.com/vim/vim), [Rex](https://www.superlogical.com/rex), [herdr](https://herdr.dev), [Ghostty](https://ghostty.org), [tmux](https://github.com/tmux/tmux) (deprecated in favor of Rex), [Fira Code Nerd Font](https://github.com/ryanoasis/nerd-fonts)
- **Git:** [git](https://git-scm.com), [Delta](https://github.com/dandavison/delta), [lazygit](https://github.com/jesseduffield/lazygit), [GitHub CLI](https://cli.github.com), [Worktrunk](https://worktrunk.dev), [Hunk](https://hunk.dev), [Betterleaks](https://betterleaks.com), [Lefthook](https://github.com/evilmartians/lefthook)
- **Runtimes and services:** [mise](https://mise.jdx.dev), [Overmind](https://github.com/DarthSim/overmind), [Docker Desktop](https://www.docker.com/products/docker-desktop), [lazydocker](https://github.com/jesseduffield/lazydocker), [mkcert](https://github.com/FiloSottile/mkcert), [Heroku CLI](https://devcenter.heroku.com/articles/heroku-cli)
- **Databases:** [PostgreSQL 19](https://www.postgresql.org), [pgvector](https://github.com/pgvector/pgvector), [Redis](https://redis.io)
- **Documents and media:** [Poppler](https://poppler.freedesktop.org), [Pandoc](https://pandoc.org), [resvg](https://github.com/linebender/resvg), [FFmpeg](https://ffmpeg.org)
- **System:** [btop](https://github.com/aristocratos/btop), [Secretive](https://github.com/maxgoedjen/secretive)
- **Agents:** [Claude Code](https://claude.com/product/claude-code), [Codex](https://github.com/openai/codex), [Antigravity CLI](https://antigravity.google/product/antigravity-cli), [OpenCode](https://opencode.ai), [Claude](https://claude.com/download), [ChatGPT](https://chatgpt.com), [CodexBar](https://codexbar.app), [agent-browser](https://agent-browser.dev), [Firecrawl](https://www.firecrawl.dev), [Plannotator](https://plannotator.ai)
- **Browsers:** [Firefox](https://www.mozilla.org/firefox/), [Chrome](https://www.google.com/chrome/), [Brave](https://brave.com)
- **Apps:** [Hex](https://anoma.ly/hex/), [Loom](https://www.loom.com), [Word](https://www.microsoft.com/en-US/microsoft-365/word), [Drata Agent](https://drata.com), [Windows App](https://aka.ms/WindowsApp), [Obsidian](https://obsidian.md), [Proton VPN](https://protonvpn.com), [Raycast](https://www.raycast.com), [Slack](https://slack.com), [Tailscale](https://tailscale.com), [Tuple](https://tuple.app)

## Quick reference

### Navigation and files

- `z <dir>` / `zi` (`zoxide`) — jump to frecent directories (`zi` opens fuzzy picker with preview)
- `Ctrl-G` — fuzzy `cd` into any subdirectory here
- `l` / `la` / `lsd` (`eza`) — list files / incl. dotfiles / dirs only (`eza --tree -L 2` for trees)
- `bat <file>` — view files with syntax highlighting (`man <cmd>` uses it automatically)

### Finding and searching

- `ff [query]` — fuzzy-find files (`Enter` Vim, `Ctrl-O` `bat`, `Ctrl-Y` copy path); on Omarchy, `ff` is Omarchy's own picker, which prints the path
- `rgf [query]` — live search text inside files (`Ctrl-T` toggles `rg`/`fzf`, `Enter` Vim at line, `Ctrl-Y` copy `file:line`)
- `Ctrl-T` — fuzzy-insert file path(s) into the command line
- `**<Tab>` — fuzzy completion (`cd **`, `vim **`, `export **`, `ssh **`, `kill -9 **`); not on Omarchy, which loads only fzf's key bindings
- `fd <pattern>` / `rg <pattern>` — non-interactive file and text search (for piping/scripts)
- Inside `fzf`: `Ctrl-/` toggles preview, `Shift-Up`/`Shift-Down` scrolls 1 line, `Ctrl-D`/`Ctrl-U` scrolls half a page, `Ctrl-Y` copies selection(s)

### History and command-line editing

- `Ctrl-R` (`atuin`) — fuzzy search command history (press `Ctrl-R` again to cycle workspace/global/session/directory)
- `Ctrl-A` / `Ctrl-E` — jump to start / end of line
- `Ctrl-W` — delete previous word; `Ctrl-U` / `Ctrl-K` — delete to start / end of line
- `Ctrl-X Ctrl-E` — edit the current command in Vim
- `!!` — repeat last command (`sudo !!`); `!$` — last argument of previous command

### Data and piping

- `cmd1 | cmd2` — pipe output; `cmd > file` / `>> file` — write / append; `2>&1` — merge stderr
- `xargs` — turn stdin lines into arguments (e.g. `rg -l foo | xargs bat`)
- `jq` / `yq` — slice and transform JSON / YAML and TOML
- `head` / `tail -f` — top lines / live-follow logs; `sort | uniq -c` — count occurrences; `wc -l` — count lines

### Git and workflow

- `g` (`git`), `lg` (`lazygit`), `wt` (`worktrunk`), `hunk` (diff review), `gh` (GitHub PRs and issues)

## Updating

macOS:

```sh
cd ~/code/dotfiles && git pull && ./install.sh --packages
brew bundle upgrade --file=Brewfile
brew bundle cleanup --file=Brewfile   # --force removes
mise upgrade
ya pkg upgrade
plannotator update
```

Omarchy:

```sh
omarchy-update
cd ~/code/dotfiles && git pull && ./install.sh --packages
mise upgrade
ya pkg upgrade
plannotator update
```

Debian:

```sh
sudo apt-get update && sudo apt-get upgrade
cd ~/code/dotfiles && git pull && ./install.sh --packages
mise upgrade
```

Dev machine (pulls the dotfiles and runs `install.sh --devbox` again):

```sh
devbox-update
```
