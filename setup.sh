#!/usr/bin/env bash
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Detect architecture
ARCH=$(uname -m)
case "$ARCH" in
x86_64)
  ARCH_NVIM="amd64"
  ARCH_LAZYGIT="x86_64"
  ;;
aarch64)
  ARCH_NVIM="arm64"
  ARCH_LAZYGIT="arm64"
  ;;
*)
  echo "Unsupported architecture: $ARCH"
  exit 1
  ;;
esac

echo "Detected architecture: $ARCH"

echo "Updating system"
sudo apt update

echo "Installing base packages and services"
sudo apt install -y \
  curl unzip build-essential xz-utils \
  ripgrep fd-find fzf htop

echo "Installing Neovim"
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${ARCH_NVIM}.tar.gz
sudo tar -C /opt -xzf nvim-linux-${ARCH_NVIM}.tar.gz
sudo ln -sf /opt/nvim-linux-${ARCH_NVIM}/bin/nvim /usr/local/bin/nvim
rm nvim-linux-${ARCH_NVIM}.tar.gz

echo "Installing lazygit"
LAZYGIT_VERSION=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest | grep -Po '"tag_name": "v\K[^"]*')
curl -Lo /tmp/lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LAZYGIT_VERSION}_Linux_${ARCH_LAZYGIT}.tar.gz"
tar -C /tmp -xf /tmp/lazygit.tar.gz lazygit
sudo install /tmp/lazygit /usr/local/bin
rm -f /tmp/lazygit /tmp/lazygit.tar.gz

echo "Installing ble.sh"
curl -L https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly.tar.xz | tar xJf - -C /tmp
bash /tmp/ble-nightly/ble.sh --install ~/.local/share
rm -rf /tmp/ble-nightly

echo "Applying shell config"
ln -sf "$REPO_DIR/.bashrc" ~/.bashrc

echo "Setting up Neovim config"
mkdir -p ~/.config
if [ ! -d "$HOME/.config/nvim" ]; then
  git clone https://github.com/Teukufazariz/nvim.git ~/.config/nvim
fi
nvim --headless "+Lazy! sync" +qa
