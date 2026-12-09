# AGENTS.md

Personal dotfiles for macOS, Omarchy (Arch Linux), and Debian VMs. This is the only agent instructions file; don't add a CLAUDE.md.

## Install

- `./install.sh` symlinks files into place, backs up anything real it would replace into a `0700` per-run directory under `~/.dotfiles-backup`, and is safe to re-run. Its `link` calls are the map: add new dotfiles there. `--packages` installs packages (`Brewfile` on macOS, `omarchy/packages` on Omarchy, `debian/packages` + Rex + mise + interactive optional bundles + `mise install` on Debian; `--brew` is a macOS alias); `--all` also adds vim-plug, hostname, tpm (macOS/Omarchy only), and login shell (macOS); `--main` adds main-Mac-only desktop app assignments and login items. `~/.gitconfig` stays machine-owned (including `~/.gitconfig_dotfiles`, `~/.gitconfig_betterleaks`, and `~/.gitconfig_local`) so `git config --global` never edits the checkout. `~/.gitconfig_betterleaks` is linked only when `mise` has installed `betterleaks` and Git is >= 2.54 (native config hooks).
- It detects `macos`, `omarchy` (requires `/usr/share/omarchy` or `omarchy-pkg-add`, not plain Arch `pacman`), or `debian`. Every platform gets the shared links at the top (aliases, git defaults/ignore, Vim, atuin, starship, bat, Claude Code hooks/statusline under `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`, and agent skills) plus the Claude Code and Codex settings merges. macOS links both `~/.bash_profile` and `~/.bashrc`. Omarchy owns and rewrites `~/.bashrc` and `~/.config/tmux/tmux.conf`, so beyond the shared + `herdr`/`mise` links it links individual entries inside `config/hypr` and appends source lines to `~/.bashrc`, `~/.bash_profile` (for non-interactive login shells), and `~/.config/tmux/tmux.conf`, so ours load last and win. Debian links `debian/mise.toml` to `~/.config/mise/config.toml` (optional bundles link into `~/.config/mise/conf.d/`), skips desktop/multiplexer configs (`hypr`, `ghostty`, `herdr`, `tmux`, `tpm`), and hooks `~/.bashrc` plus `~/.profile` (POSIX-safe) or `~/.bash_profile` for non-interactive login shells.
- Where an app keeps its own files in a folder (herdr's sockets, other tools' skills), link the entries inside it, not the folder.
- On macOS it also sets keyboard shortcuts and Dock settings with `defaults write` (the "Keyboard and desktops" step); add new system settings there.
- `claude/settings.json` is merged into `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json` with `claude/merge.jq`, not linked. The merge only adds, so when you remove or change an entry, put its old form in `claude/retired.json`; the merge deletes exact matches first.
- `codex/config.toml` is merged into `${CODEX_HOME:-~/.codex}/config.toml` with `codex/merge.awk`, not linked, so trusted projects, plugins, MCP servers, comments, and managed blocks (such as nono's) stay intact.
- `Brewfile` (macOS), `omarchy/packages` (Omarchy), and `debian/packages` + `debian/mise*.toml` (Debian): curated by hand, not dumped. On macOS, whatever `Brewfile` omits, `brew bundle cleanup` removes.

## Rules

- Public repo: never name the employer or the work app, commit messages included. Nothing private or machine-specific: git identity lives in `~/.gitconfig_local`, account selectors in `~/.extra`.
- `bash_profile` and `bashrc`: what non-interactive shells and agents need goes above the `[[ $- == *i* ]] || return` guard; prompt, completion and key bindings below it.
- mise owns every runtime (Ruby, Node, uv; Rust per checkout); uv manages Python.
- Vim only. Keep the `{{{`/`}}}` fold markers in `vimrc`.
- tmux is deprecated in favor of Rex (kept as fallback and for Overmind); tmux and herdr share keys: prefix `C-s`, vim-aware `C-h/j/k/l`.
- Hyprland is Lua: overrides go in `config/hypr/{input,looknfeel,monitors,bindings,autostart}.lua` (only `hyprsunset.conf` and `xdph.conf` stay hyprlang). Validate with `hyprctl reload && hyprctl configerrors`. Omarchy's bar, launcher and lock are set in `~/.config/omarchy/shell.json`, not here.
- Bash, not zsh; 2-space indentation; Gruvbox dark everywhere.
