#!/usr/bin/env bash
# Run only on websites after verifying the Wallet vhost cache policy.
# Arguments: uploaded archive, its SHA256, and the prepared wallet-release.txt value.
set -Eeuo pipefail
umask 077
die() { printf 'FAIL [%s]: %s\n' "${STEP:-arguments}" "$*" >&2; exit 1; }
[[ $# == 3 && $EUID == 0 ]] || { echo "Usage (root): $0 ARCHIVE SHA256 RELEASE_HASH" >&2; exit 2; }
STEP=arguments
ARCHIVE=$(realpath -e -- "$1") || die 'Archive path does not exist'
[[ -f $ARCHIVE && -r $ARCHIVE ]] || die 'Archive must be a readable regular file'
EXPECTED_SHA=${2,,}
EXPECTED_RELEASE=${3,,}
[[ $EXPECTED_SHA =~ ^[0-9a-f]{64}$ && $EXPECTED_RELEASE =~ ^[0-9a-f]{64}$ ]] || die "Expected archive SHA256 and release hash (64 hexadecimal digits each)"
HOST=wallet.testnet.scavium.network
CAPTCHA_HOST=captcha.wallet.testnet.scavium.network
LOCAL_IP=${WALLET_LOCAL_IP:-127.0.0.1}
LIVE="/var/www/$HOST"
RELEASE_ID="wallet-impl26.2.9-$(date -u +%Y%m%dT%H%M%SZ)"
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
  if [[ $rc != 0 ]]; then
    printf "DEPLOYMENT FAILED [%s] (exit %s)\n" "$STEP" "$rc" >&2
  fi
  if [[ $ROLLBACK == 1 ]]; then
    echo 'DEPLOYMENT FAILED — executing rollback'
    if [[ -e "$LIVE" ]]; then mv -T "$LIVE" "$FAILED" || { echo "ROLLBACK FAILED: cannot move candidate; backup: $BACKUP" >&2; return 1; }; fi
    mv -T "$BACKUP" "$LIVE" || { echo "ROLLBACK FAILED: cannot restore backup: $BACKUP" >&2; return 1; }
    echo 'ROLLBACK: PASS'
  fi
  return "$rc"
}
trap rollback EXIT
# ERR provides the failed phase and exact line for unexpected command failures.
# No argument expansion, signed URLs or raw environment data is printed.
trap 'printf "FAIL [%s] at line %s (exit %s)\n" "$STEP" "$LINENO" "$?" >&2' ERR
STEP=evidence
install -d -m 0700 "$BACKUP_DIR" "$EVIDENCE"
https_get() {
  local host=$1 file=$2; shift 2
  curl -fsS --noproxy '*' --max-time 60 --resolve "$host:443:$LOCAL_IP" "$@" "https://$host/$file"
}
require_no_store() {
  local file=$1
  local headers
  headers=$(https_get "$HOST" "$file" -I | tr -d '\r') || die "HTTPS header request failed: $file"
  if grep -Eiq '^clear-site-data:' <<< "$headers"; then
    echo "FAIL: destructive Clear-Site-Data header for $file"
    return 1
  fi
  grep -Eiq '^cache-control:[[:space:]]*([^,]*,[[:space:]]*)*no-store([[:space:]]*(,|$))' <<< "$headers" ||
    { echo "FAIL: missing no-store for $file"; return 1; }
}
STEP=preflight-https
echo '===== PREFLIGHT: existing HTTPS and cache policy ====='
nginx -t
for file in index.html flutter_bootstrap.js main.dart.js captcha_bridge.js flutter_service_worker.js; do
  require_no_store "$file"
done
STEP=preflight-isolated-bridge
https_get "$CAPTCHA_HOST" bridge.js -o "$EVIDENCE/served-isolated-bridge.js"
echo "$ISOLATED_SHA  $EVIDENCE/served-isolated-bridge.js" | sha256sum -c -
STEP=archive-sha
install -m 0600 "$ARCHIVE" "$EVIDENCE/wallet.tar.gz"
echo "$EXPECTED_SHA  $EVIDENCE/wallet.tar.gz" | sha256sum -c -
STEP=stage-extract
mkdir "$STAGE"
# Archive is trusted only after the externally provided SHA256 is checked.
tar --no-same-owner --no-same-permissions --touch -xzf "$EVIDENCE/wallet.tar.gz" -C "$STAGE"
test -z "$(find "$STAGE" ! -type d ! -type f -print -quit)" || die "Unexpected non-regular file in stage"
STEP=stage-resources
resources=(index.html flutter_bootstrap.js main.dart.js captcha_bridge.js flutter_service_worker.js manifest.json version.json wallet-release.txt)
for file in "${resources[@]}"; do
  [[ -f "$STAGE/$file" && -s "$STAGE/$file" ]] || die "Missing or empty staged resource: $file"
done
test -d "$STAGE/assets" || die "Missing staged assets directory"
test -d "$STAGE/canvaskit" || die "Missing staged canvaskit directory"
STEP=stage-release-marker
# Exactly 64 lowercase hex characters and one LF. Command substitution strips
# trailing newlines; a literal byte comparison rejects CRLF, missing LF, and
# extra newline(s), without silently modifying the verified archive.
cmp -s "$STAGE/wallet-release.txt" <(printf '%s\n' "$EXPECTED_RELEASE") ||
  die 'wallet-release.txt must contain the supplied release hash followed by exactly one LF (65 ASCII bytes); run prepare_web_release_26_2_5.py and recreate the archive'
STEP=stage-entrypoints
for file in flutter_bootstrap.js captcha_bridge.js; do
  grep -Fq "$file?release=$EXPECTED_RELEASE" "$STAGE/index.html" || die "Unversioned staged entrypoint: $file"
done
grep -Fq 'main.dart.js?release=' "$STAGE/flutter_bootstrap.js" || die 'Staged bootstrap is not release-versioned'
grep -Fq 'self.registration.unregister()' "$STAGE/flutter_service_worker.js" || die 'Staged retirement worker is missing unregister'
echo "$BRIDGE_SHA  $STAGE/captcha_bridge.js" | sha256sum -c -
STEP=stage-permissions
chown -R root:root "$STAGE"
find "$STAGE" -type d -exec chmod 0755 {} +
find "$STAGE" -type f -exec chmod 0644 {} +
(cd "$STAGE"; find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$EVIDENCE/SHA256SUMS"
STEP=swap-preconditions
[[ -d "$LIVE" && ! -L "$LIVE" ]] || die "Expected existing real live directory"
[[ ! -e "$BACKUP" && ! -L "$BACKUP" ]] || die "Backup destination already exists"
STEP=swap
mv -T "$LIVE" "$BACKUP"
ROLLBACK=1
mv -T "$STAGE" "$LIVE"
STEP=smoke-https
echo '===== HTTPS SMOKE ====='
for file in "${resources[@]}"; do
  request=$file
  case $file in
    main.dart.js|captcha_bridge.js|flutter_bootstrap.js) request="$file?release=$EXPECTED_RELEASE";;
  esac
  require_no_store "$request"
  https_get "$HOST" "$request" -o "$EVIDENCE/served-$file"
  cmp -s "$LIVE/$file" "$EVIDENCE/served-$file" || die "Served bytes differ: $file"
  echo "PASS: $file"
done
# Ensure the root document and representative local mutable asset files are fresh.
require_no_store ''
https_get "$HOST" '' -o "$EVIDENCE/served-root.html"
cmp -s "$LIVE/index.html" "$EVIDENCE/served-root.html" || die "Served root differs from staged index.html"
for subdir in assets canvaskit; do
  sample=$(find "$LIVE/$subdir" -type f -print -quit)
  test -n "$sample" || die "No representative file under $subdir"
  require_no_store "${sample#"$LIVE/"}"
done
STEP=smoke-isolated-bridge
https_get "$CAPTCHA_HOST" bridge.js -o "$EVIDENCE/served-isolated-bridge.js"
echo "$ISOLATED_SHA  $EVIDENCE/served-isolated-bridge.js" | sha256sum -c -
STEP=smoke-nginx
nginx -t
ROLLBACK=0
printf 'DEPLOYMENT: PASS\nRELEASE: %s\nBACKUP: %s\nEVIDENCE: %s\n' "$RELEASE_ID" "$BACKUP" "$EVIDENCE"
