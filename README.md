# Dotfiles

Bash, Vim, tmux and git config for macOS and [Omarchy](https://omarchy.org) (Arch).

## Install

```sh
git clone https://github.com/Sergio-e/dotfiles.git ~/code/dotfiles
cd ~/code/dotfiles
./install.sh --all   # symlinks, tpm, vim-plug; on macOS also brew bundle
```

Re-running is safe. Anything real that would be overwritten is moved to
`~/.dotfiles-backup/<timestamp>/` first. Put your git name and email in
`~/.gitconfig_local`, which the script creates empty if it is missing.

The script picks what to link from `uname -s`:

| | macOS | Omarchy |
| --- | --- | --- |
| Shell | `bash_profile` | Omarchy's `~/.bashrc`, plus one line sourcing `bashrc` |
| Packages | `Brewfile` | preinstalled; the script lists the few that are not |
| Ruby, Node | `config/mise/config.toml`, then `mise install` | Omarchy's mise |
| Terminal | `config/ghostty` | Omarchy's |
| Desktop | | `config/hypr` |
| tmux | `tmux.conf` linked to `~/.tmux.conf` | Omarchy's `~/.config/tmux/tmux.conf`, plus one line sourcing `tmux.conf` |
| Both | `aliases`, `gitconfig`, `vim/vimrc`, `config/herdr`, `config/starship.toml` | same |

## Tools

- [Ghostty](https://ghostty.org) is a fast, native terminal emulator.
- [starship](https://starship.rs) is the shell prompt.
- [herdr](https://herdr.dev) runs coding agents side by side.
- [mise](https://mise.jdx.dev) manages the Ruby and Node versions.
- [Vim](https://github.com/vim/vim) is a highly configurable text editor built to make creating and changing any kind of text very efficient.
- [tmux](https://github.com/tmux/tmux) is a terminal multiplexer: it enables a number of terminals to be created, accessed, and controlled from a single screen.
- [lazygit](https://github.com/jesseduffield/lazygit) simple terminal UI for git commands.
- [Overmind](https://github.com/DarthSim/overmind) is a process manager for Procfile-based applications and tmux.
- [fzf](https://github.com/junegunn/fzf) is a general-purpose command-line fuzzy finder.
- [Vifm](https://vifm.info/) is a file manager with curses interface, which provides Vi[m]-like environment for managing objects within file systems.
- [Maccy](https://github.com/p0deje/Maccy) is a lightweight clipboard manager for macOS.
- [ripgrep](https://github.com/BurntSushi/ripgrep) a code searching tool, with a focus on speed.
- [eza](https://github.com/eza-community/eza) a modern replacement for `ls`.
- [bat](https://github.com/sharkdp/bat) a `cat` clone with syntax highlighting and Git integration.
- [sd](https://github.com/chmln/sd) is an intuitive find & replace CLI.
- [Delta](https://github.com/dandavison/delta) A syntax-highlighting pager for git, diff, and grep output
- [bottom](https://github.com/ClementTsang/bottom) a process/system visualization and management application.
- [glow](https://github.com/charmbracelet/glow) Render markdown on the CLI
- [BetterSnapTool](https://apps.apple.com/us/app/bettersnaptool/id417375580?mt=12) easy window resize & organize

## Other

### Tmux config

The prefix is `C-s`. Remap caps lock to control so it can be pressed from the
home row: [OS X: Caps Lock to Control](https://stackoverflow.com/questions/162896/emacs-on-mac-os-x-leopard-key-bindings).

### References

- [Upcase](https://thoughtbot.com/upcase/)
- [Command line tools](https://jvns.ca/blog/2022/04/12/a-list-of-new-ish--command-line-tools/)
- [Modern Unix](https://github.com/ibraheemdev/modern-unix)
