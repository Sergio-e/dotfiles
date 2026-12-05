# AGENTS.md

Personal dotfiles for macOS and Omarchy (Arch Linux). This is the only agent instructions file; don't add a CLAUDE.md.

## Install

- `./install.sh` symlinks files into place, backs up anything real it would replace and is safe to re-run. Its `link` calls are the map: add new dotfiles there. `--brew` adds `brew bundle install`; `--all` also adds tpm and vim-plug; `--main` adds main-Mac-only desktop app assignments and login items.
- It branches on `uname -s`. Both systems get the shared links at the top (aliases, git, Vim, herdr, starship, bat). Omarchy owns and rewrites `~/.bashrc` and `~/.config/tmux/tmux.conf`, so beyond those it links only `config/hypr` and appends a line to each of those files that sources `bashrc` / `tmux.conf`, so ours load last and win.
- Where an app keeps its own files in a folder (herdr's sockets, other tools' skills), link the entries inside it, not the folder.
- On macOS it also sets keyboard shortcuts and Dock settings with `defaults write` (the "Keyboard and desktops" step); add new system settings there.
- `claude/settings.json` is merged into `~/.claude/settings.json` with `claude/merge.jq`, not linked. The merge only adds, so when you remove or change an entry, put its old form in `claude/retired.json`; the merge deletes exact matches first.
- `Brewfile`: one list for every Mac, curated by hand, not `brew bundle dump`. Whatever it omits, `brew bundle cleanup` removes.

## Rules

- Public repo: never name the employer or the work app, commit messages included. Nothing private or machine-specific: git identity lives in `~/.gitconfig_local`, account selectors in `~/.extra`.
- `bash_profile`: what non-interactive shells and agents need goes above the `[[ $- == *i* ]] || return` guard; prompt, completion and key bindings below it.
- mise owns every runtime (Ruby, Node, uv; Rust per checkout); uv manages Python.
- Vim only. Keep the `{{{`/`}}}` fold markers in `vimrc`.
- tmux and herdr share keys: prefix `C-s`, vim-aware `C-h/j/k/l`.
- Hyprland is Lua: overrides go in `config/hypr/{input,looknfeel,monitors,bindings,autostart}.lua` (only `hyprsunset.conf` and `xdph.conf` stay hyprlang). Validate with `hyprctl reload && hyprctl configerrors`. Omarchy's bar, launcher and lock are set in `~/.config/omarchy/shell.json`, not here.
- Bash, not zsh; 2-space indentation; Gruvbox dark everywhere.
