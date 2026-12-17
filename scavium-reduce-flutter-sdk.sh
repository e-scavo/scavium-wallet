#!/usr/bin/env bash
set -euo pipefail
BASE=$(realpath "${1:-$HOME/scavium/flutter-offline}")
PROJECT=$(realpath "${2:-$HOME/scavium/scavium-wallet}")
SRC="$BASE/sdk-inspection/flutter"
[[ -d "$SRC/.git" && -f "$PROJECT/pubspec.lock" ]]
WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT
cp -a "$SRC" "$WORK/flutter"
SDK="$WORK/flutter"
CACHE="$SDK/bin/cache"
rm -rf -- "$SDK/.pub-preload-cache" "$SDK/engine" "$SDK/examples" "$SDK/docs" "$SDK/dev" "$CACHE/flutter_web_sdk"
find "$CACHE/artifacts/engine" -mindepth 1 -maxdepth 1 -type d \( -name 'android-*' -o -name 'linux-x64-profile' -o -name 'linux-x64-release' \) -exec rm -rf -- {} +
# Preserve Git metadata and exact revision; avoid rewriting the checkout.
tar -xzf "$BASE/scavium-wallet-pub-cache.tar.gz" -C "$WORK"
export PUB_CACHE="$WORK/pub-cache" CI=true FLUTTER_SUPPRESS_ANALYTICS=true
export PATH="$SDK/bin:$PATH"
mkdir "$WORK/wallet"
tar -C "$PROJECT" --exclude=.git --exclude=.dart_tool --exclude=.fvm --exclude=build -cf - . | tar -C "$WORK/wallet" -xf -
cd "$WORK/wallet"
# Require a network-isolated namespace; do not silently fall back online.
if unshare -Urn true 2>/dev/null; then
  OFFLINE=(unshare -Urn --)
else
  echo 'ERROR: unshare -Urn unavailable; offline verification cannot proceed.' >&2
  exit 1
fi
(
  "${OFFLINE[@]}" flutter --version
  "${OFFLINE[@]}" dart --version
  "${OFFLINE[@]}" flutter pub get --offline --enforce-lockfile
  cmp pubspec.lock "$PROJECT/pubspec.lock"
  "${OFFLINE[@]}" flutter analyze --no-pub
) 2>&1 | tee "$BASE/reduced-analyze.log"
# Package the tested SDK, preserving executable bits and symlinks.
OUT="$BASE/scavium-flutter-sdk-analysis-linux-x64.tar.gz"
tar -C "$WORK" -czf "$OUT.tmp" flutter
mv -- "$OUT.tmp" "$OUT"
cd "$BASE"
sha256sum "$(basename "$OUT")" scavium-wallet-pub-cache.tar.gz > SHA256SUMS-analysis
ls -lh "$OUT" scavium-wallet-pub-cache.tar.gz
cat SHA256SUMS-analysis
