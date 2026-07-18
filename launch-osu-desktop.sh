#!/bin/bash
set -u

export OSU_SUPPRESS_ELEVATED_WARNING=1

export DISPLAY=:98
export SDL_VIDEODRIVER=x11
export WAYLAND_DISPLAY=""
export PULSE_SINK=dummy_sink

exec 9>/tmp/osu-client.lock
if ! flock -n 9; then
    xmessage -center -buttons OK:0 \
        "osu! 已经打开，或者 /preview 正在渲染。请先关闭另一个 osu! 进程。"
    exit 3
fi

FRAMEWORK_CONFIG=/root/.local/share/osu-development/framework.ini
mkdir -p "$(dirname "$FRAMEWORK_CONFIG")"
touch "$FRAMEWORK_CONFIG"
if grep -q '^FrameSync =' "$FRAMEWORK_CONFIG"; then
    sed -i 's/^FrameSync =.*/FrameSync = VSync/' "$FRAMEWORK_CONFIG"
else
    printf 'FrameSync = VSync\n' >> "$FRAMEWORK_CONFIG"
fi

cd /app/osu
mkdir -p /run/osu-novnc
OSU_GROUP_PID=""
cleanup() {
    trap - EXIT INT TERM
    if [ -n "$OSU_GROUP_PID" ]; then
        kill -TERM -- "-$OSU_GROUP_PID" 2>/dev/null || true
        wait "$OSU_GROUP_PID" 2>/dev/null || true
    fi
    rm -f /run/osu-novnc/osu-desktop.pgid
}
trap cleanup EXIT INT TERM

setsid dotnet '/app/osu/osu!.dll' \
    > /tmp/osu-desktop.log 2>&1 &
OSU_GROUP_PID=$!
printf '%s\n' "$OSU_GROUP_PID" > /run/osu-novnc/osu-desktop.pgid
wait "$OSU_GROUP_PID"
