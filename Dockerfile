# Build-Umgebung für OpenDTU-OnBattery (Firmware + WebApp)
FROM ubuntu:24.04

ARG NODE_MAJOR=24
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        git python3 python3-pip python3-venv curl ca-certificates jq \
    && curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && npm install -g yarn \
    && rm -rf /var/lib/apt/lists/*

# PlatformIO in eigenem venv (Ubuntu 24.04 erlaubt kein systemweites pip)
RUN python3 -m venv /opt/pio \
    && /opt/pio/bin/pip install --no-cache-dir --upgrade pip platformio
ENV PATH="/opt/pio/bin:${PATH}"

# Quellcode gehört dem Host-User -> git soll trotzdem nicht meckern
RUN git config --system --add safe.directory '*'

# Caches landen im gemounteten /cache, damit die Toolchain nicht jedes Mal neu lädt
ENV HOME=/cache/home \
    PLATFORMIO_CORE_DIR=/cache/platformio \
    YARN_CACHE_FOLDER=/cache/yarn \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0

WORKDIR /src
