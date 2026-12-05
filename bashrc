# Omarchy: sourced from the end of ~/.bashrc (install.sh adds the line), after
# Omarchy's own defaults, so anything set here wins. macOS uses bash_profile.

export PATH="${BASH_SOURCE[0]%/*}/bin:$PATH"
export ATUIN_CONFIG_DIR="$HOME/.config/atuin"

# ~/.extra is for settings that should not be committed.
for file in ~/.{aliases,extra}; do
	# shellcheck source=/dev/null
	[ -r "$file" ] && [ -f "$file" ] && source "$file";
done;
unset file;

# Shell history (config/atuin/config.toml). Runs after Omarchy's fzf and starship.
[[ $- == *i* ]] && command -v atuin > /dev/null && eval "$(atuin init bash)"
