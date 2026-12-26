#!/bin/bash
set -e

mkdir -p /home/ubuntu/downloads

aria2c --enable-rpc --rpc-listen-all=true --rpc-allow-origin-all \
  --rpc-listen-port=6800 --dir=/home/ubuntu/downloads \
  --rpc-secret="${ARIA2_SECRET:-}" --daemon=true

python3 -m http.server 8080 --directory /app/ariang &
uvicorn ytdlp_server:app --host 0.0.0.0 --port 8090 &
exec uvicorn server:app --host 0.0.0.0 --port 8085