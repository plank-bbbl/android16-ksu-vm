#!/usr/bin/env bash
# Build skeleton APK with SDK build-tools only (no Gradle).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/usr/local/lib/android/sdk}}"
BT="$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1)"
PLATFORM="$(ls -d "$SDK"/platforms/android-*/ | sort -V | tail -1)"
echo "build-tools=$BT platform=$PLATFORM"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/classes" "$ROOT/out"
javac -encoding UTF-8 -source 17 -target 17 -cp "$PLATFORM/android.jar" -d "$WORK/classes" \
  "$ROOT/app/src/app/android16ksuvm/MainActivity.java"
"$BT/d8" --lib "$PLATFORM/android.jar" --output "$WORK" \
  $(find "$WORK/classes" -name '*.class')
"$BT/aapt2" link -o "$WORK/unsigned.apk" -I "$PLATFORM/android.jar" \
  --manifest "$ROOT/app/AndroidManifest.xml" --min-sdk-version 26 --target-sdk-version 35
(cd "$WORK" && zip -q unsigned.apk classes.dex)
"$BT/zipalign" -f 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
if [ ! -f "$ROOT/out/debug.keystore" ]; then
  keytool -genkeypair -keystore "$ROOT/out/debug.keystore" -storepass android \
    -keypass android -alias debug -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android16KSUVM, O=plank-bbbl" >/dev/null 2>&1
fi
"$BT/apksigner" sign --ks "$ROOT/out/debug.keystore" --ks-pass pass:android \
  --key-pass pass:android --out "$ROOT/out/android16-ksu-vm.apk" "$WORK/aligned.apk"
"$BT/apksigner" verify "$ROOT/out/android16-ksu-vm.apk"
ls -lh "$ROOT/out/android16-ksu-vm.apk"
