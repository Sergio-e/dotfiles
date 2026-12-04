# Brewfile: the root list for `brew bundle` on macOS. Curated by hand, not
# with `brew bundle dump`.
#
# Always pass the same absolute path to install, check and cleanup, so all
# three evaluate every entry this Mac selects:
#
#   brew bundle install --file="$HOME/code/dotfiles/Brewfile"
#   brew bundle check   --file="$HOME/code/dotfiles/Brewfile"
#   brew bundle cleanup --file="$HOME/code/dotfiles/Brewfile"  # lists; --force removes
#   brew bundle upgrade --file="$HOME/code/dotfiles/Brewfile"  # deliberate upgrades, greedy casks too
#
# Each Mac lists its profiles in ~/.config/dotfiles/brew-profiles, one per
# line; blank lines and # comments are ignored, and `baseline` must be listed
# too. Each profile is a file in brew/. Any problem with the selector stops
# evaluation, so a cleanup can't run against a partial list.

profiles = %w[baseline rails legacy-db personal work agent-apps]
selector = File.expand_path("~/.config/dotfiles/brew-profiles")

unless File.file?(selector)
  raise "#{selector} is missing. List this Mac's profiles in it, one per line, from: #{profiles.join(" ")}"
end

selected = File.readlines(selector, chomp: true).map { |line| line.sub(/#.*/, "").strip }.reject(&:empty?)

unknown = selected - profiles
raise "#{selector}: unknown profile #{unknown.join(", ")}; allowed: #{profiles.join(" ")}" if unknown.any?

repeated = selected.select { |profile| selected.count(profile) > 1 }.uniq
raise "#{selector}: listed more than once: #{repeated.join(", ")}" if repeated.any?

raise "#{selector}: baseline must be listed" unless selected.include?("baseline")

selected.each do |profile|
  fragment = File.join(File.dirname(__FILE__), "brew", "#{profile}.rb")
  raise "missing fragment #{fragment}" unless File.file?(fragment)

  instance_eval(File.read(fragment), fragment)
end
