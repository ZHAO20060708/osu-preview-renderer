#!/bin/bash
set -e

NODE_PID=""
export OSU_SUPPRESS_ELEVATED_WARNING=1

# Root containers cannot use PulseAudio's regular per-user startup mode.
# Run a minimal system instance and expose only an anonymous local Unix socket.
echo "Starting PulseAudio daemon..."
# A container restart keeps its writable layer. Remove stale runtime files left
# by a previous unclean exit, otherwise PulseAudio will fail forever in the
# restart loop because the Unix socket/pid still exists.
rm -f /tmp/pulseaudio.socket /var/run/pulse/pid /run/pulse/pid
pulseaudio \
    --system \
    --daemonize=yes \
    --exit-idle-time=-1 \
    --disallow-exit \
    --disallow-module-loading=no \
    -n \
    -L "module-native-protocol-unix auth-anonymous=1 socket=/tmp/pulseaudio.socket" \
    --log-target=stderr

for _ in $(seq 1 20); do
    pactl info >/dev/null 2>&1 && break
    sleep 0.25
done
pactl info >/dev/null

# We create a dummy sink here so pactl get-default-sink doesn't fail later in record_headless.sh
echo "Creating dummy PulseAudio sink..."
pactl load-module module-null-sink sink_name=dummy_sink sink_properties=device.description=Dummy_Sink
echo "Setting default PulseAudio sink..."
pactl set-default-sink dummy_sink

cleanup() {
    trap - EXIT INT TERM
    [ -n "$NODE_PID" ] && kill "$NODE_PID" 2>/dev/null || true
    /app/novnc-desktop.sh stop >/dev/null 2>&1 || true
    pulseaudio --kill 2>/dev/null || true
    wait 2>/dev/null || true
}
trap cleanup EXIT INT TERM

echo "Starting Node.js GUI server..."
cd /app/gui
node server.js &
NODE_PID=$!
wait "$NODE_PID"
