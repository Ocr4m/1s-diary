#!/bin/sh
# Re-exports docs/store/icon-512.png from docs/store/icon.svg. Play wants a 32-bit PNG;
# rsvg-convert writes RGB for an opaque image, so png_add_alpha.py adds the alpha channel.
set -eu
cd "$(dirname "$0")/.."
rsvg-convert -w 512 -h 512 docs/store/icon.svg -o docs/store/icon-512.png
python3 -I tool/png_add_alpha.py docs/store/icon-512.png
