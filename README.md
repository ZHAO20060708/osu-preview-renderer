# Unofficial lazer headless preview renderer

An unofficial container service that renders osu! beatmaps through a pinned
osu!lazer build and returns H.264/AAC MP4 previews over a small HTTP API. It is
the renderer used by
[`astrbot_plugin_osu_preview`](https://github.com/ZHAO20060708/astrbot_plugin_osu_preview).

This project is not affiliated with or endorsed by ppy. The image is intended
for non-commercial use because the compiled client contains osu! resources
covered primarily by CC BY-NC 4.0. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Features

- osu!standard, taiko, catch and mania rendering.
- NVIDIA OpenGL/NVENC acceleration with Xvfb/libx264 fallback.
- 720p or 1080p at 30 or 60 fps.
- EZ, HR, HD, FL, DT and HT, including custom DT/HT rates.
- Mania scroll speed, star-sorted difficulty inspection and clip rendering.
- Optional minimal noVNC maintenance desktop.
- Argon as the default skin for every ruleset.

The repository and image contain no beatmaps, music or third-party skins.

## Start the renderer

CPU fallback:

```bash
podman compose up -d
```

NVIDIA through Podman CDI:

```bash
podman compose -f compose.yml -f compose.nvidia.yml up -d
```

The example binds the API to `127.0.0.1:3000`. When AstrBot runs in another
container, put both services on the same private Compose network and call
`http://osu-previewer:3000`; do not expose this unauthenticated API publicly.

## Custom skins

Argon is always used when no skin is requested. To use your own legally
obtained skin:

1. Create `custom-skins/` next to `compose.yml`.
2. Put one or more `.osk` files in that directory.
3. Keep the provided read-only mount:
   `./custom-skins:/custom-skins:ro,Z`.
4. Set the AstrBot plugin's `default_skin` to a distinctive part of the skin's
   internal name, for example `My Skin 2026`.
5. Render once. The service imports a temporary copy into the persistent lazer
   database, records the archive checksum to avoid duplicate imports, and leaves
   the mounted archive unchanged.

If the internal skin name is unknown, check the renderer log after the first
attempt; imported names are logged. Missing or invalid requested skins fall
back to Argon. The service never downloads skins automatically.

## Persistent data

- `/root/.local/share/osu-development`: lazer database and imported skins.
- `/root/.local/share/osu/Downloads`: `.osz` files shared with the caller.
- `/custom-skins`: optional, read-only user-provided `.osk` archives.

Do not commit any of these directories. The supplied ignore files reject
`.osk`, `.osz`, Realm databases, logs and rendered MP4 files.

## Build provenance

The image build fetches ppy/osu revision
`415ddf803b79a04d28770dff451a0a8f82911125`, verifies and applies the patch in
`patches/`, then publishes only the Release output into the runtime stage.
The upstream source tree and .NET SDK are not copied into the final image.

## noVNC

The desktop is not started with the container. Start it only when needed:

```bash
podman exec osu-previewer /app/novnc-desktop.sh start
```

Then visit `http://127.0.0.1:6080/vnc.html?autoconnect=1&resize=scale`.
Stop it afterwards with:

```bash
podman exec osu-previewer /app/novnc-desktop.sh stop
```

The VNC server has no password and port 6080 is deliberately bound to
localhost. Do not change that binding on an untrusted network.
