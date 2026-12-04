# Dotfiles

Bash, Vim, tmux and git config for macOS and [Omarchy](https://omarchy.org) (Arch).

## Install

```sh
git clone https://github.com/Sergio-e/dotfiles.git ~/code/dotfiles
cd ~/code/dotfiles
./install.sh --all   # symlinks, tpm, vim-plug; on macOS also brew bundle
```

Re-running is safe: anything real it would overwrite moves to
`~/.dotfiles-backup/<timestamp>/`. Put your git name and email in
`~/.gitconfig_local`. On Omarchy only the shared files and `config/hypr` are
linked; `bashrc` and `tmux.conf` are sourced from Omarchy's own files.

On macOS, `brew bundle cleanup --file="$HOME/code/dotfiles/Brewfile"` lists
what the `Brewfile` doesn't; add `--force` to remove it.

## Tools

- [Ghostty](https://ghostty.org): terminal
- [Starship](https://starship.rs): shell prompt
- [herdr](https://herdr.dev): coding agents side by side
- [mise](https://mise.jdx.dev): every runtime (Ruby, Node, uv, Rust)
- [Vim](https://github.com/vim/vim): editor
- [tmux](https://github.com/tmux/tmux): terminal multiplexer
- [Worktrunk](https://worktrunk.dev): one git worktree per task
- [lazygit](https://github.com/jesseduffield/lazygit): terminal UI for git
- [Hunk](https://hunk.dev): interactive diff review
- [Delta](https://github.com/dandavison/delta): syntax-highlighting pager for git
- [Betterleaks](https://betterleaks.com): secret scan before each commit
- [Secretive](https://github.com/maxgoedjen/secretive): SSH keys in the Secure Enclave
- [Overmind](https://github.com/DarthSim/overmind): runs Procfiles in tmux
- [fzf](https://github.com/junegunn/fzf): fuzzy finder
- [ripgrep](https://github.com/BurntSushi/ripgrep): fast code search
- [ast-grep](https://ast-grep.github.io): search and rewrite code by syntax tree
- [eza](https://github.com/eza-community/eza): `ls` replacement
- [bat](https://github.com/sharkdp/bat): `cat` with syntax highlighting
- [btop](https://github.com/aristocratos/btop): processes and resource use
- [Poppler](https://poppler.freedesktop.org), [Pandoc](https://pandoc.org) and [resvg](https://github.com/linebender/resvg): turn PDFs, Office files and SVGs into text and images agents can read

The remaining macOS packages in the [Brewfile](Brewfile):

- Shell and terminal: `bash`, `bash-completion@2`, `zoxide`, `font-fira-code-nerd-font`
- Files and media: `fd`, `glow`, `jq`, `ffmpeg`
- Git and hooks: `git`, `gh`, `lefthook`
- Development services: `lazydocker`, `docker-desktop`, `mkcert`, `heroku`
- Databases: `postgresql@19`, `pgvector`, `redis`
- Authentication: `pam-reattach` (Touch ID for sudo inside tmux)
- Agents and companion apps: `claude-code@latest`, `codex`, `antigravity-cli`, `opencode`, `claude`, `chatgpt`, `codexbar`
- Browsers: `firefox`, `google-chrome`, `brave-browser`
- Apps: `loom`, `microsoft-word`, `drata-agent`, `windows-app`, `obsidian`, `protonvpn`, `slack`, `tailscale-app`, `tuple`

## macOS settings

- Caps Lock as Control, for the tmux prefix `C-s`: System Settings > Keyboard >
  Keyboard Shortcuts > Modifier Keys.
- Spotlight with clipboard results replaces a clipboard manager; built-in
  window tiling replaces a snapping app.
