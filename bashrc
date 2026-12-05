# Omarchy: sourced from the end of ~/.bashrc (install.sh adds the line), after
# Omarchy's own defaults, so anything set here wins. macOS uses bash_profile.

export PATH="${BASH_SOURCE[0]%/*}/bin:$PATH"

# ~/.extra is for settings that should not be committed.
for file in ~/.{aliases,extra}; do
	# shellcheck source=/dev/null
	[ -r "$file" ] && [ -f "$file" ] && source "$file";
done;
unset file;
