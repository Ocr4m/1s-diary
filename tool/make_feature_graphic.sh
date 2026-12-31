#!/bin/sh
# Re-exports docs/store/feature-graphic-{en,de}.png from their SVGs. The text is Roboto Medium,
# taken from Flutter's bundled Material fonts so the result doesn't depend on installed fonts.
# Play wants 24-bit PNG without alpha, which rsvg-convert writes for an opaque image.
set -eu
cd "$(dirname "$0")/.."
# flutter is often a symlink (e.g. Homebrew), so resolve it to find the SDK's bin/cache.
fonts="$(dirname "$(readlink -f "$(command -v flutter)")")/cache/artifacts/material_fonts"
[ -f "$fonts/Roboto-Medium.ttf" ] || { echo "Roboto-Medium.ttf not found in $fonts" >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/fonts.conf" <<CONF
<?xml version="1.0"?>
<fontconfig><dir>$fonts</dir><cachedir>$tmp/cache</cachedir></fontconfig>
CONF
for lang in en de; do
  FONTCONFIG_FILE="$tmp/fonts.conf" PANGOCAIRO_BACKEND=fc \
    rsvg-convert "docs/store/feature-graphic-$lang.svg" -o "docs/store/feature-graphic-$lang.png"
done
