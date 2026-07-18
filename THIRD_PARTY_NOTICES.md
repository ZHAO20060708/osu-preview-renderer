# Third-party notices

This repository contains original container integration code and a patch for
the upstream osu!lazer client. The repository-level MIT licence only covers
the original work in this repository.

## osu!lazer

- Project: <https://github.com/ppy/osu>
- Pinned revision: `415ddf803b79a04d28770dff451a0a8f82911125`
- Licence: MIT
- Copyright: ppy Pty Ltd and contributors

The upstream MIT licence and copyright notice are retained in the source tree
used during the image build.

## osu! resources

- Project: <https://github.com/ppy/osu-resources>
- Licence: predominantly CC BY-NC 4.0; some fonts have separate licences

The compiled lazer client depends on these resources. This restriction means
the distributed renderer image is intended for non-commercial use. Consult
the upstream resource repository for the complete per-file terms.

## Other runtime components

The image also contains Ubuntu packages, the .NET runtime, Node.js, Express,
FFmpeg, PulseAudio, noVNC and their transitive dependencies. Each component
retains its own licence. The container image is not relicensed as a whole
under this repository's MIT licence.

## Branding

"osu!" and "ppy" are trademarks of ppy Pty Ltd. This project is unofficial,
is not endorsed by ppy, and does not grant rights to use their branding in
advertising or promotion.

No beatmaps, music, gameplay videos or third-party skin archives are included.
