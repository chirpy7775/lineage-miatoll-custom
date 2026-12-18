#!/usr/bin/env bash
# Build LineageOS 24 for miatoll (release-keys from vendor/lineage-priv/keys).
# Usage: bash build.sh            - full ROM zip (m bacon), copied to $OUT_DIR
#        bash build.sh <targets>  - only these modules, e.g. `bash build.sh Settings`
# Per-host settings (OUT_DIR, RELEASE_CERT_SHA256) may live in ~/.config/lineage-miatoll.conf.
CONF=${CONF:-$HOME/.config/lineage-miatoll.conf}
[ -f "$CONF" ] && . "$CONF"
T=${T:-$HOME/android/lineage-miatoll}
OUT_DIR=${OUT_DIR:-$HOME/lineage-out}
# Leading part of the SHA-256 fingerprint of your releasekey certificate (empty = no check).
# The certificate is public (it is inside every OTA zip); the check guards against producing
# a zip that cannot be installed over the current ROM without Format Data.
RELEASE_CERT_SHA256=${RELEASE_CERT_SHA256:-}
export PATH=~/bin:$PATH USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache CCACHE_DIR=$HOME/.ccache
cd "$T" || exit 1
source build/envsetup.sh
breakfast miatoll userdebug
start=$(date +%s)
if [ $# -gt 0 ]; then m "$@" -j"$(nproc)"; else m bacon -j"$(nproc)"; fi
rc=$?
echo "=== BUILD EXIT=$rc, $(( ($(date +%s)-start)/60 )) min"
[ $# -eq 0 ] && [ $rc -eq 0 ] || exit $rc
zip=$(ls -t out/target/product/miatoll/lineage-24.0-*-miatoll.zip | head -1)
mkdir -p "$OUT_DIR"
dst=$OUT_DIR/lineage-24.0-$(date +%Y%m%d)-release-keys-miatoll.zip
[ -e "$dst" ] && dst=${dst%.zip}-$(date +%H%M).zip
cp "$zip" "$dst"
cert=$(unzip -p "$dst" META-INF/com/android/otacert | openssl x509 -noout -fingerprint -sha256 | sed 's/.*=//')
if [ -n "$RELEASE_CERT_SHA256" ]; then
  case "$cert" in
    "$RELEASE_CERT_SHA256"*) ;;
    *) echo "ERROR: the zip is NOT signed with your key ($cert): it cannot be installed over the current ROM"; exit 1;;
  esac
fi
printf '\nDone:\n  %s\n  sha256 %s\n  signed by %s...\n' "$dst" "$(sha256sum "$dst" | cut -c1-64)" "${cert:0:11}"
echo "Install: adb sideload this zip over the installed ROM (no Format Data needed)."
