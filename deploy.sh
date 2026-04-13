# deploy.sh
set -e

SERVER=ubuntu@15.232.23.30
KEY=Group5-aform-riz-key.pem

echo "Build the binaries"
GOOS=linux GOARCH=arm64 go build -o bin/server ./cmd/server
GOOS=linux GOARCH=arm64 go build -o bin/worker ./cmd/worker
GOOS=linux GOARCH=arm64 go build -o bin/seed ./cmd/seed

echo "Transferring files"
rsync -avz -e "ssh -i $KEY" --rsync-path="sudo rsync" \
  bin \
  migrations \
  static \
  templates \
  .env \
  $SERVER:/opt/aform/

echo "Files deployed"

ssh -i $KEY $SERVER "sudo useradd --system --home /opt/aform --shell /usr/sbin/nologin aform || true"
ssh -i $KEY $SERVER "sudo chown -R aform:aform /opt/aform"
