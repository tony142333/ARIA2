#!/bin/bash
set -e

TARGET_BRANCH="${git_branch}"

export DEBIAN_FRONTEND=noninteractive
apt-get update

# 1. Install Docker & bring up Aria2 / AriaNg first
curl -fsSL https://get.docker.com -o get-docker.sh
sh get-docker.sh
systemctl start docker
systemctl enable docker

mkdir -p /home/ubuntu/downloads
chown ubuntu:ubuntu /home/ubuntu/downloads

docker run -d \
  --name aria2 \
  --restart=unless-stopped \
  -p 6800:6800 \
  -v /home/ubuntu/downloads:/downloads \
  -e PUID=1000 \
  -e PGID=1000 \
  -e RPC_SECRET=aria2secret \
  -e EXTRA_ARGS="--auto-file-renaming=true --allow-overwrite=false --check-certificate=false" \
  p3terx/aria2-pro

docker run -d \
  --name ariang \
  --restart=unless-stopped \
  -p 8080:6880 \
  p3terx/ariang

# 2. Deferred setup: Install host packages and Stream Grabber
apt-get install -y python3-pip python3-venv aria2 git awscli

rm -rf /home/ubuntu/stream-grabber-app
git clone -b "$TARGET_BRANCH" https://github.com/tony142333/stream-grabber-app.git /home/ubuntu/stream-grabber-app
chown -R ubuntu:ubuntu /home/ubuntu/stream-grabber-app

sudo -u ubuntu bash << 'USER_EOF'
cd /home/ubuntu/stream-grabber-app
python3 -m venv venv
source venv/bin/activate
pip install --no-cache-dir --upgrade pip
pip install --no-cache-dir -r requirements.txt
playwright install --with-deps chromium
USER_EOF

cat << 'SERVICE_EOF' > /etc/systemd/system/stream-grabber.service
[Unit]
Description=EC2 Stream Grabber FastAPI Console
After=network.target

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/home/ubuntu/stream-grabber-app
ExecStart=/home/ubuntu/stream-grabber-app/venv/bin/uvicorn server:app --host 0.0.0.0 --port 8085
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
SERVICE_EOF

systemctl daemon-reload
systemctl enable --now stream-grabber.service

aws s3 cp s3://mybuckets123tarunv7/scripts/upload.sh /home/ubuntu/upload.sh --region ap-south-2
chown ubuntu:ubuntu /home/ubuntu/upload.sh
chmod +x /home/ubuntu/upload.sh