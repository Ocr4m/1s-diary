#!/usr/bin/env bash
# Fails when R8 added casts to LogSessionId, a class that only exists from Android 12 on: such an
# app crashes on Android 11 when it makes a video (see android/app/proguard-rules.pro).
#
# Usage: tool/check_android11_casts.sh <app.apk|app.aab>
set -euo pipefail

archive="$1"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
dexdump="$(find "$sdk/build-tools" -name dexdump | sort | tail -1)"
if [[ -z "$dexdump" ]]; then
  echo "No dexdump found in $sdk/build-tools" >&2
  exit 1
fi
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
unzip -q "$archive" '*.dex' -d "$work"
find "$work" -name '*.dex' -exec "$dexdump" -d {} \; > "$work/code.txt"
if ! grep -aq 'LogSessionId' "$work/code.txt"; then
  echo "The app's code doesn't mention LogSessionId at all; is this check still needed?" >&2
  exit 1
fi
if grep -a 'check-cast.*Landroid/media/metrics/LogSessionId;' "$work/code.txt"; then
  echo "These casts crash the app on Android 11" >&2
  exit 1
fi
echo "No casts that crash on Android 11"
