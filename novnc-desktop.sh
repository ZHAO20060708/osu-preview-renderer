#!/bin/bash
set -u

STATE_DIR=/run/osu-novnc
DISPLAY_NUMBER=:98
mkdir -p "$STATE_DIR"

read_pid() {
    local file="$STATE_DIR/$1.pid"
    [ -s "$file" ] && cat "$file"
}

pid_is_alive() {
    local pid
    pid=$(read_pid "$1")
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
}

write_pid() {
    printf '%s\n' "$2" > "$STATE_DIR/$1.pid"
}

wait_for_display() {
    for _ in $(seq 1 60); do
        DISPLAY="$DISPLAY_NUMBER" xdpyinfo >/dev/null 2>&1 && return 0
        sleep 0.25
    done
    return 1
}

status_desktop() {
    pid_is_alive websockify && pid_is_alive x11vnc && \
        DISPLAY="$DISPLAY_NUMBER" xdpyinfo >/dev/null 2>&1
}

stop_desktop() {
    local pgid pid name
    if [ -s "$STATE_DIR/osu-desktop.pgid" ]; then
        pgid=$(cat "$STATE_DIR/osu-desktop.pgid")
        kill -TERM -- "-$pgid" 2>/dev/null || true
    fi

    for name in websockify x11vnc pcmanfm openbox dbus display; do
        pid=$(read_pid "$name")
        [ -n "$pid" ] && kill "$pid" 2>/dev/null || true
    done

    for _ in $(seq 1 30); do
        status_desktop || break
        sleep 0.1
    done
    rm -rf "$STATE_DIR"
}

start_display() {
    local pci_bus bus_id pid
    if nvidia-smi -L >/dev/null 2>&1; then
        pci_bus=$(nvidia-smi --query-gpu=pci.bus_id --format=csv,noheader | head -n 1)
        bus_id=$(echo "$pci_bus" | sed -E 's/^[0-9A-Fa-f]{4,8}:([0-9A-Fa-f]{2}):([0-9A-Fa-f]{2})\.([0-9])$/PCI:\1:\2:\3/' | sed -E 's/PCI:0*([0-9A-Fa-f]+):0*([0-9A-Fa-f]+):/PCI:\1:\2:/')
        sed "s/@BUS_ID@/$bus_id/" /app/xorg-nvidia-headless.conf > /tmp/xorg-nvidia-desktop.conf
        Xorg "$DISPLAY_NUMBER" -noreset -nolisten tcp -ac -novtswitch -sharevts \
            -config /tmp/xorg-nvidia-desktop.conf \
            -logfile /tmp/Xorg.98.log > /tmp/Xorg.98.stdout.log 2>&1 &
        pid=$!
        write_pid display "$pid"
        if wait_for_display; then
            return 0
        fi
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi

    Xvfb "$DISPLAY_NUMBER" -screen 0 1920x1080x24 > /tmp/Xvfb.98.log 2>&1 &
    write_pid display "$!"
    wait_for_display
}

start_desktop() {
    local dbus_info dbus_pid
    status_desktop && return 0
    stop_desktop
    mkdir -p "$STATE_DIR"
    start_display || return 1

    export DISPLAY="$DISPLAY_NUMBER"
    dbus_info=$(dbus-launch --sh-syntax)
    eval "$dbus_info"
    dbus_pid=${DBUS_SESSION_BUS_PID:-}
    [ -n "$dbus_pid" ] && write_pid dbus "$dbus_pid"

    openbox > /tmp/openbox.log 2>&1 &
    write_pid openbox "$!"
    pcmanfm --desktop --profile osu-desktop > /tmp/pcmanfm-desktop.log 2>&1 &
    write_pid pcmanfm "$!"
    x11vnc -display "$DISPLAY_NUMBER" -forever -shared -nopw -localhost \
        -rfbport 5900 -noxdamage -repeat > /tmp/x11vnc.log 2>&1 &
    write_pid x11vnc "$!"
    websockify --web=/usr/share/novnc/ 6080 localhost:5900 \
        > /tmp/websockify.log 2>&1 &
    write_pid websockify "$!"

    for _ in $(seq 1 40); do
        status_desktop && return 0
        sleep 0.25
    done
    stop_desktop
    return 1
}

case "${1:-}" in
    start) start_desktop ;;
    stop) stop_desktop ;;
    status) status_desktop ;;
    restart) stop_desktop; start_desktop ;;
    *) echo "Usage: $0 {start|stop|status|restart}"; exit 2 ;;
esac
