#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
apk=false
for target in "$@"; do
  case "$target" in
    --apk) apk=true ;;
    *) echo 'Usage: bash tool/check.sh [--apk]' >&2; exit 2 ;;
  esac
done
flutter --no-version-check pub get --enforce-lockfile
flutter --no-version-check analyze --no-pub --no-fatal-infos
bash tool/test.sh all
if "$apk"; then
  flutter --no-version-check build apk --release --no-pub
  bash tool/verify_apk.sh build/app/outputs/flutter-apk/app-release.apk
fi
