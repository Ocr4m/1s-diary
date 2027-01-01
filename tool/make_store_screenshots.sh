#!/bin/sh
# Builds docs/store/screenshots/{en,de}/*.png (1440 x 2560) and the feature graphics
# docs/store/feature-graphic-{en,de}.png (1024 x 500) from the app captures in
# docs/store/source and tool/store_screenshots/page.html. Needs Google Chrome and ffmpeg.
# The captures are real app screens, 1440 x 2472, without Android's status and navigation bar.
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
fonts="$(dirname "$(readlink -f "$(command -v flutter)")")/cache/artifacts/material_fonts"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed -e "s|FONTS|file://$fonts|g" -e "s|SOURCE|file://$root/docs/store/source|g" \
  tool/store_screenshots/page.html > "$tmp/page.html"
# render <lang> <shot> <width,height> <output>
render() {
  "$chrome" --headless=new --user-data-dir="$tmp/profile" --hide-scrollbars \
    --allow-file-access-from-files --force-device-scale-factor=1 --window-size="$3" \
    --virtual-time-budget=4000 --screenshot="$tmp/shot.png" \
    "file://$tmp/page.html?lang=$1&shot=$2" 2>/dev/null
  # Play wants PNG without alpha.
  ffmpeg -nostdin -loglevel error -y -i "$tmp/shot.png" -pix_fmt rgb24 "$4"
}

for lang in en de; do
  number=0
  for shot in video share calendar private editor; do
    number=$((number + 1))
    render "$lang" "$shot" 1440,2560 "docs/store/screenshots/$lang/${number}_$shot.png"
  done
  render "$lang" banner 1024,500 "docs/store/feature-graphic-$lang.png"
done
