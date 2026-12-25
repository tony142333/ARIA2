#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive

apt-get update -y
apt-get install -y python3-venv ffmpeg unzip curl awscli

# Deno (needed for YouTube)
curl -fsSL -o /tmp/deno.zip https://github.com/denoland/deno/releases/latest/download/deno-x86_64-unknown-linux-gnu.zip
unzip -o /tmp/deno.zip -d /usr/local/bin

# App folder and page code from S3
install -d -o ubuntu -g ubuntu /home/ubuntu/ytdlp-app /home/ubuntu/downloads
aws s3 cp s3://mybuckets123tarunv7/scripts/ytdlp_page.py /home/ubuntu/ytdlp-app/ytdlp_page.py --region ap-south-2

cat > /home/ubuntu/ytdlp-app/main.py << 'PY_EOF'
from fastapi import FastAPI
from ytdlp_page import router

app = FastAPI()
app.include_router(router)
PY_EOF

python3 -m venv /home/ubuntu/ytdlp-app/venv
/home/ubuntu/ytdlp-app/venv/bin/pip install -U fastapi uvicorn "yt-dlp[default]"
chown -R ubuntu:ubuntu /home/ubuntu/ytdlp-app

cat > /etc/systemd/system/ytdlp.service << SERVICE_EOF
[Unit]
Description=yt-dlp web page
After=network.target

[Service]
User=ubuntu
WorkingDirectory=/home/ubuntu/ytdlp-app
Environment="YTDLP_PASSWORD=${ytdlp_password}"
ExecStart=/home/ubuntu/ytdlp-app/venv/bin/uvicorn main:app --host 0.0.0.0 --port 8090
Restart=always

[Install]
WantedBy=multi-user.target
SERVICE_EOF
chmod 600 /etc/systemd/system/ytdlp.service

systemctl daemon-reload
systemctl enable ytdlp
systemctl restart ytdlp