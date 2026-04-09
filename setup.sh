#!/usr/bin/env bash
set -e

echo "==> Updating system"
sudo apt update

echo "==> Installing base packages"
sudo apt install -y \
  neovim curl unzip build-essential \
  ripgrep fd-find fzf htop

echo "==> Fix fd naming"
grep -qxF 'alias fd=fdfind' ~/.bashrc || echo 'alias fd=fdfind' >>~/.bashrc

echo "==> Enable fzf keybindings"
if [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
  grep -qxF 'source /usr/share/doc/fzf/examples/key-bindings.bash' ~/.bashrc ||
    echo 'source /usr/share/doc/fzf/examples/key-bindings.bash' >>~/.bashrc
fi

echo "==> Installing lazygit"
LAZYGIT_VERSION=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest | grep -Po '"tag_name": "v\K[^"]*')
curl -Lo lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
tar xf lazygit.tar.gz lazygit
sudo install lazygit /usr/local/bin
rm lazygit lazygit.tar.gz

echo "==> Installing Starship"
if ! command -v starship &>/dev/null; then
  curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

grep -qxF 'eval "$(starship init bash)"' ~/.bashrc ||
  echo 'eval "$(starship init bash)"' >>~/.bashrc

echo "==> Cloning repos"

# shell repo
if [ ! -d "$HOME/shell" ]; then
  git clone https://github.com/Teukufazariz/shell.git ~/shell
fi

# nvim repo
if [ ! -d "$HOME/nvim" ]; then
  git clone https://github.com/Teukufazariz/nvim.git ~/nvim
fi

echo "==> Linking shell config"
if [ -f ~/shell/.bashrc ]; then
  cat ~/shell/.bashrc >>~/.bashrc
fi

echo "==> Linking Neovim config"
mkdir -p ~/.config
rm -rf ~/.config/nvim
ln -s ~/nvim ~/.config/nvim

echo "==> Installing LazyVim plugins"
nvim --headless "+Lazy! sync" +qa

echo "==> Done"
echo "Run: source ~/.bashrc"
echo "Then: nvim"
