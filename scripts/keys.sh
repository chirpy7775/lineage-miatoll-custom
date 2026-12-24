#!/usr/bin/env bash
# Create your signing keys. Once; every later build must use the same keys.
#
# Usage: scripts/keys.sh
#
# This is the key set of LineageOS (lineage/scripts/lineage-priv-template) plus the keys named in
# EXTRA_KEYS in device.conf. The Android build cannot use keys with a passphrase.
set -euo pipefail
source "$(dirname "$0")/common.sh"
need_tree
[ ! -e "$KEYS" ] || die "$KEYS already exists. New keys would mean wiping the phone, so they are never replaced."
new=$KEYS.new
[ ! -e "$new" ] || die "$new is left over from an interrupted run. Delete it and try again."
mkdir -p "$(dirname "$KEYS")" "$LOGS"
cp -r "$LOS_TREE/lineage/scripts/lineage-priv-template" "$new"
chmod 700 "$new"
log "creating the keys, about a minute"
(cd "$new" && ./keys.sh; for k in ${EXTRA_KEYS:-}; do ./make_key.sh "$k"; done) > "$LOGS/keys.log" 2>&1 || true
for k in releasekey platform shared media networkstack avb ${EXTRA_KEYS:-}; do
  [ -s "$new/$k.pk8" ] && [ -s "$new/$k.x509.pem" ] || die "key $k was not created, see $LOGS/keys.log"
done
for k in $(grep -o ':.*override' "$new/keys.mk" | sort -u); do
  [ -s "$new/${k:1}.pk8" ] || die "key ${k:1} was not created, see $LOGS/keys.log"
done
mv "$new" "$KEYS"
cat <<EOF

The keys are in $KEYS
Copy this directory to a USB stick or another safe place NOW. If you lose it, the next update of
the phone means erasing everything on it. Never publish it: whoever has it can sign updates for
your phone.
Next: ./los build
EOF
