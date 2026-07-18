ARG DOTNET_VERSION=8.0

FROM mcr.microsoft.com/dotnet/sdk:${DOTNET_VERSION}-jammy AS builder

ARG OSU_COMMIT=415ddf803b79a04d28770dff451a0a8f82911125
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends git ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY patches /tmp/patches
RUN git init /src \
    && cd /src \
    && git remote add origin https://github.com/ppy/osu.git \
    && git fetch --depth 1 origin "${OSU_COMMIT}" \
    && git checkout --detach FETCH_HEAD \
    && git apply --check /tmp/patches/*.patch \
    && git apply /tmp/patches/*.patch \
    && dotnet publish osu.Desktop/osu.Desktop.csproj \
        --configuration Release \
        --output /out \
        --no-self-contained \
        -p:DebugSymbols=false \
        -p:DebugType=None

FROM mcr.microsoft.com/dotnet/runtime:${DOTNET_VERSION}-jammy

ARG OSU_COMMIT=415ddf803b79a04d28770dff451a0a8f82911125
LABEL org.opencontainers.image.title="Unofficial lazer headless preview renderer" \
      org.opencontainers.image.description="Headless beatmap rendering service for the AstrBot osu preview plugin" \
      org.opencontainers.image.source="https://github.com/ZHAO20060708/osu-preview-renderer" \
      org.opencontainers.image.revision="${OSU_COMMIT}" \
      io.github.zhao20060708.osu-upstream-commit="${OSU_COMMIT}"

ENV DEBIAN_FRONTEND=noninteractive \
    DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1 \
    OSU_SUPPRESS_ELEVATED_WARNING=1 \
    PULSE_SERVER=unix:/tmp/pulseaudio.socket \
    PULSE_COOKIE=/tmp/pulseaudio.cookie

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl ffmpeg xvfb xserver-xorg-core x11-utils \
        x11-xserver-utils pulseaudio dbus-x11 libgl1-mesa-dri libegl1-mesa \
        openbox pcmanfm x11vnc novnc websockify adwaita-icon-theme \
        libpulse0 libasound2 fonts-noto-cjk fonts-noto-core \
    && curl -fsSL https://deb.nodesource.com/setup_20.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app/osu
COPY --from=builder /out/ /app/osu/
COPY --from=builder /src/record_headless.sh /app/osu/record_headless.sh

WORKDIR /app/gui
COPY gui/package.json gui/package-lock.json /app/gui/
RUN npm ci --omit=dev \
    --registry=https://registry.npmjs.org \
    --fetch-retries=3 \
    --fetch-timeout=60000 \
    && npm cache clean --force
COPY gui/server.js /app/gui/server.js

COPY xorg-nvidia-headless.conf /app/xorg-nvidia-headless.conf
COPY launch-osu-desktop.sh novnc-desktop.sh docker-entrypoint.sh /app/
RUN chmod +x /app/osu/record_headless.sh /app/*.sh \
    && mkdir -p /root/Desktop /root/.config/pcmanfm/osu-desktop /custom-skins
COPY osu-desktop.desktop file-manager.desktop /root/Desktop/
COPY pcmanfm-desktop.conf /root/.config/pcmanfm/osu-desktop/desktop-items-0.conf
RUN chmod +x /root/Desktop/*.desktop

EXPOSE 3000 6080
HEALTHCHECK --interval=10s --timeout=5s --start-period=30s --retries=30 \
    CMD curl -fsS http://127.0.0.1:3000/api/status || exit 1

ENTRYPOINT ["/app/docker-entrypoint.sh"]
