#!/usr/bin/env bash
set -e

echo "==> Installing base packages"
sudo apt update
sudo apt install -y neovim curl ripgrep fd-find fzf build-essential unzip

echo "==> Fixing fd naming"
if ! command -v fd &>/dev/null; then
  echo 'alias fd=fdfind' >>~/.bashrc
fi

echo "==> Enabling fzf keybindings"
if [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
  echo 'source /usr/share/doc/fzf/examples/key-bindings.bash' >>~/.bashrc
fi

echo "==> Cloning dotfiles"
if [ ! -d "$HOME/dotfiles" ]; then
  git clone https://github.com/Teukufazariz/nvim.git ~/dotfiles
fi

echo "==> Linking Neovim config"
mkdir -p ~/.config
rm -rf ~/.config/nvim
ln -s ~/dotfiles/nvim ~/.config/nvim

echo "==> Installing Neovim plugins (LazyVim)"
nvim --headless "+Lazy! sync" +qa

echo "==> Done. Restart shell or run: source ~/.bashrc"
