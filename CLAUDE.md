# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Personal dotfiles repo used on both macOS and Omarchy (Arch Linux). Config files are symlinked from this repo into their expected locations. `./install.sh` creates every symlink idempotently and backs up anything real it would replace; `./install.sh --brew` also runs `brew bundle` (macOS only), and `--all` adds tpm and vim-plug. The symlink map lives in the `link` calls in that script, so add new dotfiles there.

`install.sh` branches on `uname -s`. Shared links (aliases, git, vim, herdr, starship) go everywhere. macOS also gets `bash_profile`, `tmux.conf`, `nvim`, `config/mise` and `config/ghostty`. Omarchy keeps its own shell rc, terminal and Neovim, and its updates rewrite `~/.bashrc` and `~/.config/tmux/tmux.conf` in place, so there the script also links `config/hypr` and appends one line to each of those two files that sources `bashrc` / `tmux.conf` (the `hook` calls). tmux loads `~/.config/tmux/tmux.conf` after `~/.tmux.conf`, so sourcing from the end of Omarchy's file is what lets our settings win.

## Repository Structure

- `bash_profile` — macOS shell config (Homebrew, completion, mise); sources `~/.{aliases,extra}`; starship prompt last
- `bashrc` — Omarchy shell additions, sourced from the end of `~/.bashrc`; sources `~/.{aliases,extra}`
- `aliases` — Shell aliases and small functions shared by both (navigation, git, Rails, ctags, opencode, claude)
- `vim/vimrc` — Vim config (vim-plug, gruvbox theme, ALE linting, vim-rspec, fzf)
- `nvim/` — Neovim config (Lua-based, packer, LSP via mason/lspconfig)
- `tmux.conf` — Tmux config (prefix: `C-s`, gruvbox theme, vim-tmux-navigator, TPM plugins)
- `config/herdr/` — herdr config mirroring the tmux keys (prefix `C-s`); `navigate.sh` gives vim-aware `C-h/j/k/l` like vim-tmux-navigator. Linked file by file, since `~/.config/herdr` also holds herdr's sockets and logs
- `config/mise/config.toml` — Default Ruby and Node versions for mise, macOS only (Omarchy ships its own mise config). A project's `.ruby-version` overrides it
- `gitconfig` — Git config (delta pager, aliases); user info loaded from `~/.gitconfig_local`
- `config/ghostty/config.ghostty` — Terminal config, macOS only. Cmd+[ / Cmd+] type `C-s p` / `C-s n` to switch tmux windows
- `alacritty.toml` — Old terminal config, kept until Ghostty has settled in
- `config/starship.toml` — Prompt, on both macOS and Omarchy
- `config/hypr/` — Omarchy/Linux desktop config (Hyprland in Lua)
- `bin/tat` — Script to attach/create tmux session named after current directory
- `Brewfile` — macOS package list; `brew bundle`. Curated by hand, not `brew bundle dump`. No Arch equivalent tracked — `install.sh` prints the few packages Omarchy lacks
- `install.sh` — Idempotent symlink + bootstrap script

## Key Conventions

- **Editor**: Vim (primary), Neovim (secondary Lua-based config)
- **Vim leader key**: Space
- **Tmux prefix**: `C-s` (not the default `C-b`)
- **Indentation**: 2 spaces (tabs expanded)
- **Color scheme**: Gruvbox dark throughout (vim, tmux, lightline/lualine)
- **Git pager**: delta with custom decorations theme
- **Search**: ripgrep (vim `grepprg`, fzf file listing); preinstalled on Omarchy
- **Shell**: Bash (not zsh). On macOS, Homebrew lives at `/opt/homebrew` (Apple Silicon); on Omarchy, system bash and pacman-installed tools
- **Window manager (Linux)**: Hyprland via Omarchy; the bar, launcher, and idle/lock run in the Omarchy shell (configured in `~/.config/omarchy/shell.json`, not tracked here); no equivalent on macOS
- **Ruby and Node**: mise (`mise activate bash` in `bash_profile`); bundler; linting via rubocop (through ALE in vim)

## When Editing Dotfiles

- Vim config uses folding with `{{{`/`}}}` markers — preserve these when editing `vimrc`
- The `gitconfig` deliberately excludes user name/email — those live in `~/.gitconfig_local`
- Tmux uses vim-tmux-navigator for seamless `C-h/j/k/l` pane/split navigation
- Hyprland is configured in Lua: user overrides go in `config/hypr/{input,looknfeel,monitors,bindings,autostart}.lua`, loaded after Omarchy's defaults. Validate with `hyprctl reload && hyprctl configerrors`. Only `hyprsunset.conf` and `xdph.conf` remain hyprlang
- Neovim plugin setup is in `nvim/lua/plugins-setup.lua` (packer); individual plugin configs are in `nvim/lua/plugins/`
