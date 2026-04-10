#!/usr/bin/env bash
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Updating system"
sudo apt update

echo "Installing base packages and services"
sudo apt install -y \
  curl unzip build-essential \
  ripgrep fd-find fzf htop \
  postgresql redis-server rabbitmq-server nginx certbot \
  python3-certbot-nginx

echo "Installing Neovim"
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-arm64.tar.gz
sudo tar -C /opt -xzf nvim-linux-arm64.tar.gz
sudo ln -sf /opt/nvim-linux-arm64/bin/nvim /usr/local/bin/nvim
rm nvim-linux-arm64.tar.gz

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

echo "Testing the services"
for svc in postgresql redis-server rabbitmq-server; do
	if ! sudo systemctl is-active --quiet "$svc"; then
		echo "ERROR: $svc is not running. Aborting."
		exit 1
	fi
done

# there should be an if else around here, if the service is not running then stop.

echo "Configuring PostgreSQL"
sudo -u postgres psql -c "CREATE USER aform WITH PASSWORD 'aform';" || true
sudo -u postgres psql -c "CREATE DATABASE aform OWNER aform;" || true

echo "Preparing application directory"
sudo mkdir -p /opt/aform
sudo useradd --system --home /opt/aform --shell /usr/sbin/nologin aform || true
sudo chown -R aform:aform /opt/aform

echo "Running migrations"
set -a && source /opt/aform/.env && set +a
psql "$DATABASE_URL" -f /opt/aform/migrations/001_init.sql

echo "Seeding admin"
ADMIN_EXISTS=$(cd /tmp && sudo -u postgres psql -d aform -tAc "SELECT COUNT(*) FROM admins;")
if [ "$ADMIN_EXISTS" -eq "0" ]; then
  sudo -u aform /opt/aform/bin/seed
else
  echo "Admin already exists, skipping seed."
fi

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
    server_name group5-aform-riz.devopsinstitute.id;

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

echo "Systemd activation"

sudo systemctl enable --now aform-server aform-worker

echo "Certbot setup"
sudo certbot --nginx -d group5-aform-riz.devopsinstitute.id

sudo nginx -t
sudo systemctl reload nginx

