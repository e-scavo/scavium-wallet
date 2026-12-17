#!/usr/bin/env bash
# Run only on websites after verifying the Wallet vhost cache policy.
# Arguments: uploaded archive, its SHA256, and the prepared wallet-release.txt value.
set -euo pipefail
umask 077
[[ $# == 3 && $EUID == 0 ]] || { echo "Usage (root): $0 ARCHIVE SHA256 RELEASE_HASH"; exit 2; }
ARCHIVE=$(realpath "$1")
EXPECTED_SHA=${2,,}
EXPECTED_RELEASE=${3,,}
[[ $EXPECTED_SHA =~ ^[0-9a-f]{64}$ && $EXPECTED_RELEASE =~ ^[0-9a-f]{64}$ ]]
HOST=wallet.testnet.scavium.network
CAPTCHA_HOST=captcha.wallet.testnet.scavium.network
LOCAL_IP=${WALLET_LOCAL_IP:-127.0.0.1}
LIVE="/var/www/$HOST"
RELEASE_ID="wallet-impl26.2.5-$(date -u +%Y%m%dT%H%M%SZ)"
STAGE="/var/www/.wallet-stage-$RELEASE_ID"
BACKUP_DIR=/var/www/.wallet-backups
BACKUP="$BACKUP_DIR/$RELEASE_ID-previous"
FAILED="$BACKUP_DIR/$RELEASE_ID-failed"
EVIDENCE="/root/scavium-wallet-deployments/$RELEASE_ID"
BRIDGE_SHA=56db3ff045f6a5b9ec38366133b77e12833fb947b3079a6dd1fb306dd659fc57
ISOLATED_SHA=d49cb817270081372481b4d27d32fb7fb6901efed7b64690fed8c27e96fd9840
ROLLBACK=0
rollback() {
  local rc=$?
  if [[ $ROLLBACK == 1 ]]; then
    echo 'DEPLOYMENT FAILED — executing rollback'
    if [[ -e "$LIVE" ]]; then mv -T "$LIVE" "$FAILED" || return 1; fi
    mv -T "$BACKUP" "$LIVE" || return 1
    echo 'ROLLBACK: PASS'
  fi
  return "$rc"
}
trap rollback EXIT
install -d -m 0700 "$BACKUP_DIR" "$EVIDENCE"
https_get() {
  local host=$1 file=$2; shift 2
  curl -fsS --noproxy '*' --max-time 60 --resolve "$host:443:$LOCAL_IP" "$@" "https://$host/$file"
}
require_no_store() {
  local file=$1
  local headers
  headers=$(https_get "$HOST" "$file" -I | tr -d '\r')
  if grep -Eiq '^clear-site-data:' <<< "$headers"; then
    echo "FAIL: destructive Clear-Site-Data header for $file"
    return 1
  fi
  grep -Eiq '^cache-control:[[:space:]]*([^,]*,[[:space:]]*)*no-store([[:space:]]*(,|$))' <<< "$headers" ||
    { echo "FAIL: missing no-store for $file"; return 1; }
}
echo '===== PREFLIGHT: existing HTTPS and cache policy ====='
nginx -t
for file in index.html flutter_bootstrap.js main.dart.js captcha_bridge.js flutter_service_worker.js; do
  require_no_store "$file"
done
https_get "$CAPTCHA_HOST" bridge.js -o "$EVIDENCE/served-isolated-bridge.js"
echo "$ISOLATED_SHA  $EVIDENCE/served-isolated-bridge.js" | sha256sum -c -
install -m 0600 "$ARCHIVE" "$EVIDENCE/wallet.tar.gz"
echo "$EXPECTED_SHA  $EVIDENCE/wallet.tar.gz" | sha256sum -c -
mkdir "$STAGE"
# Archive is trusted only after the externally provided SHA256 is checked.
tar --no-same-owner --no-same-permissions --touch -xzf "$EVIDENCE/wallet.tar.gz" -C "$STAGE"
test -z "$(find "$STAGE" ! -type d ! -type f -print -quit)"
resources=(index.html flutter_bootstrap.js main.dart.js captcha_bridge.js flutter_service_worker.js manifest.json version.json wallet-release.txt)
for file in "${resources[@]}"; do test -s "$STAGE/$file"; done
test -d "$STAGE/assets"
test -d "$STAGE/canvaskit"
test "$(cat "$STAGE/wallet-release.txt")" = "$EXPECTED_RELEASE"
for file in flutter_bootstrap.js captcha_bridge.js; do
  grep -Fq "$file?release=$EXPECTED_RELEASE" "$STAGE/index.html"
done
grep -Fq 'main.dart.js?release=' "$STAGE/flutter_bootstrap.js"
grep -Fq 'self.registration.unregister()' "$STAGE/flutter_service_worker.js"
echo "$BRIDGE_SHA  $STAGE/captcha_bridge.js" | sha256sum -c -
chown -R root:root "$STAGE"
find "$STAGE" -type d -exec chmod 0755 {} +
find "$STAGE" -type f -exec chmod 0644 {} +
(cd "$STAGE"; find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$EVIDENCE/SHA256SUMS"
test -d "$LIVE" && test ! -L "$LIVE"
test ! -e "$BACKUP"
mv -T "$LIVE" "$BACKUP"
ROLLBACK=1
mv -T "$STAGE" "$LIVE"
echo '===== HTTPS SMOKE ====='
for file in "${resources[@]}"; do
  request=$file
  case $file in
    main.dart.js|captcha_bridge.js|flutter_bootstrap.js) request="$file?release=$EXPECTED_RELEASE";;
  esac
  require_no_store "$request"
  https_get "$HOST" "$request" -o "$EVIDENCE/served-$file"
  cmp "$LIVE/$file" "$EVIDENCE/served-$file"
  echo "PASS: $file"
done
# Ensure the root document and representative local mutable asset files are fresh.
require_no_store ''
https_get "$HOST" '' -o "$EVIDENCE/served-root.html"
cmp "$LIVE/index.html" "$EVIDENCE/served-root.html"
for subdir in assets canvaskit; do
  sample=$(find "$LIVE/$subdir" -type f -print -quit)
  test -n "$sample"
  require_no_store "${sample#"$LIVE/"}"
done
https_get "$CAPTCHA_HOST" bridge.js -o "$EVIDENCE/served-isolated-bridge.js"
echo "$ISOLATED_SHA  $EVIDENCE/served-isolated-bridge.js" | sha256sum -c -
nginx -t
ROLLBACK=0
printf 'DEPLOYMENT: PASS\nRELEASE: %s\nBACKUP: %s\nEVIDENCE: %s\n' "$RELEASE_ID" "$BACKUP" "$EVIDENCE"
