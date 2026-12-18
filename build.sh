#!/usr/bin/env bash
# Linux build for PadBoard, the same steps as build.ps1 (used by GitHub Actions).
# Needs ANDROID_HOME with platforms/android-36 and build-tools/35.0.0, a JDK, and
# KS_FILE: the PKCS12 key that build.ps1 made (build\padboard-local.p12 on the laptop).
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$root/build/PadBoard.apk}"
sdk="${ANDROID_HOME:?set ANDROID_HOME}"
jar="$sdk/platforms/android-36/android.jar"
bt="$sdk/build-tools/35.0.0"
: "${KS_FILE:?set KS_FILE to the signing key}"
if [ -z "${KS_PASS:-}" ]; then KS_PASS=padboard-local-build; fi
export KS_PASS

build="$root/build"
rm -rf "$build/symbols" "$build/classes" "$build/dex"
mkdir -p "$build/symbols" "$build/classes" "$build/dex"
"$bt/aapt2" compile --dir "$root/res" -o "$build/resources.zip"
"$bt/aapt2" link -o "$build/resources.apk" --manifest "$root/AndroidManifest.xml" \
  -I "$jar" --java "$build/symbols" "$build/resources.zip"
find "$root/src" "$build/symbols" -name '*.java' > "$build/sources.txt"
javac --release 8 -encoding UTF-8 -classpath "$jar" -d "$build/classes" @"$build/sources.txt"
(cd "$build/classes" && jar cf "$build/classes.jar" .)
"$bt/d8" --release --min-api 28 --lib "$jar" --output "$build/dex" "$build/classes.jar"
cp "$build/resources.apk" "$build/unsigned.apk"
(cd "$build/dex" && zip -q "$build/unsigned.apk" classes.dex)
"$bt/zipalign" -f 4 "$build/unsigned.apk" "$build/aligned.apk"
mkdir -p "$(dirname "$out")"
"$bt/apksigner" sign --ks "$KS_FILE" --ks-key-alias padboard --ks-pass env:KS_PASS \
  --v4-signing-enabled false --out "$out" "$build/aligned.apk"
"$bt/apksigner" verify --print-certs "$out"
echo "Built $out"
