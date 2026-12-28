#!/usr/bin/env bash
# Download an Android 16 GSI (arm64, Treble) system image. ~1-2 GB.
# Default: Google GSI download page lists builds; override GSI_URL with a
# direct .zip/.img.xz link from https://developer.android.com/topic/generic-system-image/releases
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/images"; cd "$ROOT/images"
if [ -z "${GSI_URL:-}" ]; then
  echo "Set GSI_URL to an Android 16 arm64 GSI zip from:"
  echo "  https://developer.android.com/topic/generic-system-image/releases"
  echo "Pick: arm64, Android 16, e.g. aosp_arm64 (no GMS) or gms_arm64."
  exit 2
fi
f="$(basename "$GSI_URL")"
[ -f "$f" ] || curl -fL -o "$f" "$GSI_URL"
case "$f" in
  *.zip) unzip -o "$f" ;;
  *.xz) xz -dk "$f" ;;
esac
ls -lh
echo "Then: SYSTEM_IMG=$ROOT/images/system.img scripts/run-qemu.sh"
echo "Note: GSI alone has no vendor/init ramdisk; see docs/GSI.md before expecting desktop."
