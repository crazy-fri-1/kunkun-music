#!/usr/bin/env bash
# Local release APK builder (Git Bash / Linux).
# Keeps official gradle-wrapper URL for GitHub CI; uses cached deps locally.
set -euo pipefail

cd "$(dirname "$0")/.."

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
if [ -x "/e/flutter_sdk/flutter/bin/flutter" ]; then
  FLUTTER_BIN="/e/flutter_sdk/flutter/bin/flutter"
fi

export JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true"

echo "[1/2] Building release APK using cached dependencies (--no-pub)..."
"$FLUTTER_BIN" build apk --release --no-pub --android-skip-build-dependency-validation

echo "[2/2] Copying versioned APK..."
VER="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1)"
OUT="build/app/outputs/flutter-apk"
cp "$OUT/app-release.apk" "$OUT/kunkun_music_v${VER}_release.apk"
echo "Done: $(pwd)/$OUT/kunkun_music_v${VER}_release.apk"
