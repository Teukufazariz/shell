#!/usr/bin/env bash
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Updating system"
sudo apt update

echo "Installing base packages and services"
sudo apt install -y \
  neovim curl unzip build-essential \
  ripgrep fd-find fzf htop \
  postgresql redis-server rabbitmq-server nginx certbot

echo "Fixing fd naming"
grep -qxF 'alias fd=fdfind' ~/.bashrc || echo 'alias fd=fdfind' >>~/.bashrc

echo "Enabling fzf keybindings"
if [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
  grep -qxF 'source /usr/share/doc/fzf/examples/key-bindings.bash' ~/.bashrc ||
    echo 'source /usr/share/doc/fzf/examples/key-bindings.bash' >>~/.bashrc
fi

echo "Installing lazygit for ARM64"
LAZYGIT_VERSION=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest | grep -Po '"tag_name": "v\K[^"]*')
curl -Lo /tmp/lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LAZYGIT_VERSION}_Linux_arm64.tar.gz"
tar -C /tmp -xf /tmp/lazygit.tar.gz lazygit
sudo install /tmp/lazygit /usr/local/bin
rm -f /tmp/lazygit /tmp/lazygit.tar.gz

echo "Installing Go for ARM64"
curl -OL https://go.dev/dl/go1.22.5.linux-arm64.tar.gz
sudo tar -C /usr/local -xzf go1.22.5.linux-arm64.tar.gz
grep -qxF 'export PATH=$PATH:/usr/local/go/bin' ~/.bashrc || echo 'export PATH=$PATH:/usr/local/go/bin' >>~/.bashrc
rm go1.22.5.linux-arm64.tar.gz

echo "Configuring PostgreSQL"
sudo -u postgres psql -c "CREATE USER aform WITH PASSWORD 'aform';" || true
sudo -u postgres psql -c "CREATE DATABASE aform OWNER aform;" || true

echo "Preparing application directory"
sudo mkdir -p /opt/aform
sudo useradd --system --home /opt/aform --shell /usr/sbin/nologin aform || true
sudo chown -R aform:aform /opt/aform

echo "Setting up systemd services"
cat <<'EOF' | sudo tee /etc/systemd/system/aform-server.service
[Unit]
Description=aform web server
After=network.target postgresql.service redis.service rabbitmq-server.service

[Service]
User=aform
WorkingDirectory=/opt/aform
EnvironmentFile=/opt/aform/.env
ExecStart=/opt/aform/bin/server
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

cat <<'EOF' | sudo tee /etc/systemd/system/aform-worker.service
[Unit]
Description=aform submission worker
After=network.target postgresql.service rabbitmq-server.service

[Service]
User=aform
WorkingDirectory=/opt/aform
EnvironmentFile=/opt/aform/.env
ExecStart=/opt/aform/bin/worker
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload

echo "Setting up Nginx"
cat <<'EOF' | sudo tee /etc/nginx/sites-available/aform
server {
    listen 80;
    server_name _;

    location /static/ {
        alias /opt/aform/static/;
        expires 7d;
    }

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
EOF

sudo ln -sf /etc/nginx/sites-available/aform /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl restart nginx

echo "Applying shell config"
ln -sf "$REPO_DIR/.bashrc" ~/.bashrc

echo "Setting up Neovim config"
mkdir -p ~/.config
if [ ! -d "$HOME/.config/nvim" ]; then
  git clone https://github.com/Teukufazariz/nvim.git ~/.config/nvim
fi
nvim --headless "+Lazy! sync" +qa

echo "Automated setup complete"
