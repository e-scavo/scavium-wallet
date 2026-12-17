#!/usr/bin/env bash
set -euo pipefail
VERSION=3.41.5
PROJECT=$(realpath "${1:?Uso: $0 /ruta/scavium-wallet [directorio-salida]}")
OUT=$(realpath -m "${2:-$HOME/scavium-flutter-offline}")
[[ -f "$PROJECT/pubspec.yaml" && -f "$PROJECT/pubspec.lock" ]]
[[ $(uname -m) == x86_64 ]]
mkdir -p "$OUT"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export PUB_CACHE="$WORK/pub-cache" CI=true FLUTTER_SUPPRESS_ANALYTICS=true
mkdir -p "$PUB_CACHE"
curl -fL --retry 3 "https://storage.googleapis.com/flutter_infra_release/flutter/stable/linux/flutter_linux_${VERSION}-stable.tar.xz" -o "$WORK/sdk.tar.xz"
tar -xJf "$WORK/sdk.tar.xz" -C "$WORK"
export PATH="$WORK/flutter/bin:$PATH"
flutter --version | tee "$OUT/versions.txt"
git -C "$WORK/flutter" rev-parse HEAD | grep '^2c9eb20739'
dart --version 2>&1 | tee -a "$OUT/versions.txt"
mkdir "$WORK/wallet"
tar -C "$PROJECT" --exclude=.git --exclude=.dart_tool --exclude=.fvm --exclude=build -cf - . | tar -C "$WORK/wallet" -xf -
cd "$WORK/wallet"
flutter pub get --enforce-lockfile
cmp pubspec.lock "$PROJECT/pubspec.lock"
flutter pub get --offline --enforce-lockfile
set +e
flutter analyze --no-pub 2>&1 | tee "$OUT/analyze.log"
STATUS=${PIPESTATUS[0]}
set -e
printf 'Analyzer exit: %s\n' "$STATUS" | tee -a "$OUT/versions.txt"
tar -C "$WORK" -czf "$OUT/scavium-flutter-sdk-linux-x64.tar.gz" flutter
tar -C "$WORK" -czf "$OUT/scavium-wallet-pub-cache.tar.gz" pub-cache
cd "$OUT"
sha256sum scavium-flutter-sdk-linux-x64.tar.gz scavium-wallet-pub-cache.tar.gz > SHA256SUMS
ls -lh *.tar.gz
