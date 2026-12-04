# personal: public VPN egress and tailnet access.
cask "protonvpn"
cask "tailscale-app", greedy: true   # its own updater doesn't run; `brew bundle upgrade` updates it
