# rails: Lefthook hooks, local HTTPS for the add-in, Heroku deploys.
brew "lefthook"
brew "mkcert"                   # issues the localhost certificate; the app serves HTTPS with it
brew "heroku"                   # its git credential helper goes in ~/.gitconfig_local (install.sh prints it)
