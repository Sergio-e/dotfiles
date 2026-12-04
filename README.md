# Dotfiles

Bash, Vim, tmux and git config for macOS and [Omarchy](https://omarchy.org) (Arch).

## Install

```sh
git clone https://github.com/Sergio-e/dotfiles.git ~/code/dotfiles
cd ~/code/dotfiles
./install.sh --all   # symlinks, tpm, vim-plug; on macOS also brew bundle
```

On macOS, first list the Mac's Homebrew profiles in
`~/.config/dotfiles/brew-profiles`, one per line: `baseline`, plus any of
`rails`, `legacy-db`, `personal`, `work` and `agent-apps` (see `brew/`). The
`Brewfile` refuses to evaluate without that file, so `brew bundle cleanup`
never runs against a partial list. Run install, check and cleanup with the
same absolute path:

```sh
brew bundle check   --file="$HOME/code/dotfiles/Brewfile"
brew bundle cleanup --file="$HOME/code/dotfiles/Brewfile"   # add --force to remove
```

Re-running is safe. Anything real that would be overwritten is moved to
`~/.dotfiles-backup/<timestamp>/` first. Put your git name and email in
`~/.gitconfig_local`, which the script creates empty if it is missing.

The script picks what to link from `uname -s`:

| | macOS | Omarchy |
| --- | --- | --- |
| Shell | `bash_profile` | Omarchy's `~/.bashrc`, plus one line sourcing `bashrc` |
| Packages | `Brewfile` and `brew/`, by profile | preinstalled; the script lists the few that are not |
| Runtimes | `config/mise/config.toml`, then `mise install` | Omarchy's mise |
| Terminal | `config/ghostty` | Omarchy's |
| Desktop | | `config/hypr` |
| tmux | `tmux.conf` linked to `~/.tmux.conf` | Omarchy's `~/.config/tmux/tmux.conf`, plus one line sourcing `tmux.conf` |
| Git | `gitconfig_macos` (secret-scanning hook) | |
| Agents | `claude/` hook and settings, `agents/skills` | |
| Both | `aliases`, `gitconfig`, `gitignore`, `vim/vimrc`, `config/herdr`, `config/starship.toml` | same |

## Tools

- [Ghostty](https://ghostty.org) is a fast, native terminal emulator.
- [starship](https://starship.rs) is the shell prompt.
- [herdr](https://herdr.dev) runs coding agents side by side.
- [mise](https://mise.jdx.dev) manages every runtime: Ruby, Node, uv, and Rust per project.
- [Vim](https://github.com/vim/vim) is a highly configurable text editor built to make creating and changing any kind of text very efficient.
- [tmux](https://github.com/tmux/tmux) is a terminal multiplexer: it enables a number of terminals to be created, accessed, and controlled from a single screen.
- [Worktrunk](https://worktrunk.dev) creates and lists git worktrees, one per task.
- [lazygit](https://github.com/jesseduffield/lazygit) simple terminal UI for git commands.
- [Hunk](https://hunk.dev) reviews diffs interactively.
- [Delta](https://github.com/dandavison/delta) A syntax-highlighting pager for git, diff, and grep output
- [Betterleaks](https://betterleaks.com) scans staged changes for secrets before each commit.
- [Secretive](https://github.com/maxgoedjen/secretive) keeps SSH keys in the Secure Enclave.
- [Overmind](https://github.com/DarthSim/overmind) is a process manager for Procfile-based applications and tmux.
- [fzf](https://github.com/junegunn/fzf) is a general-purpose command-line fuzzy finder.
- [ripgrep](https://github.com/BurntSushi/ripgrep) a code searching tool, with a focus on speed.
- [ast-grep](https://ast-grep.github.io) searches and rewrites code by syntax tree.
- [eza](https://github.com/eza-community/eza) a modern replacement for `ls`.
- [bat](https://github.com/sharkdp/bat) a `cat` clone with syntax highlighting and Git integration.
- [btop](https://github.com/aristocratos/btop) shows processes and resource use.
- [Poppler](https://poppler.freedesktop.org), [Pandoc](https://pandoc.org) and [resvg](https://github.com/linebender/resvg) turn PDFs, Office files and SVGs into text and images agents can read.

## Other

### Tmux config

The prefix is `C-s`. Remap Caps Lock to Control so it can be pressed from the
home row: System Settings > Keyboard > Keyboard Shortcuts > Modifier Keys.

### macOS built-ins

Spotlight (with clipboard results turned on) launches apps and finds recent
clipboard entries, and macOS's own window tiling arranges windows, so no
clipboard manager or window snapping app is needed.

### Touch ID for sudo

`install.sh` prints the two lines for `/etc/pam.d/sudo_local` (pam-reattach
first, so Touch ID also works inside tmux) when they're missing.

### References

- [Upcase](https://thoughtbot.com/upcase/)
- [Command line tools](https://jvns.ca/blog/2022/04/12/a-list-of-new-ish--command-line-tools/)
- [Modern Unix](https://github.com/ibraheemdev/modern-unix)
