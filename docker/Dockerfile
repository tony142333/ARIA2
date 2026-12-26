FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
ENV HOME=/home/ubuntu
ENV PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 python3-pip python3-venv \
    aria2 ffmpeg zip rar awscli curl unzip ca-certificates libatomic1 \
    && curl -fsSL https://deno.land/install.sh | DENO_INSTALL=/usr/local sh \
    && mkdir -p /app/ariang /home/ubuntu/downloads \
    && curl -fsSL https://github.com/mayswind/AriaNg/releases/download/1.3.7/AriaNg-1.3.7-AllInOne.zip -o /tmp/ariang.zip \
    && unzip -q /tmp/ariang.zip -d /app/ariang \
    && rm -rf /tmp/ariang.zip /var/lib/apt/lists/*

WORKDIR /app

COPY stream-grabber-app/requirements.txt .
RUN pip3 install --no-cache-dir --upgrade pip && \
    pip3 install --no-cache-dir -r requirements.txt yt-dlp && \
    playwright install --with-deps chromium

COPY stream-grabber-app/ /app/
COPY ytdlp_page.py /app/ytdlp_page.py
COPY upload.sh /app/scripts/upload.sh
COPY docker/start.sh /app/start.sh

RUN chmod +x /app/start.sh /app/scripts/upload.sh && \
    printf "from fastapi import FastAPI\nfrom ytdlp_page import router\napp = FastAPI()\napp.include_router(router)\n" > /app/ytdlp_server.py

EXPOSE 6800 8080 8085 8090
CMD ["/app/start.sh"]