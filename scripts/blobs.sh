#!/usr/bin/env bash
# Get the proprietary files of the phone that LineageOS and this project may not distribute.
#
# Usage: scripts/blobs.sh               download the ROM named in device.conf and extract them
#        scripts/blobs.sh <zip>         the same with a ROM zip that you already have
#        scripts/blobs.sh --if-needed   only if they are missing or outdated (used by ./los sync)
#
# Run after the patches: they contain the list of files and the fixes for them.
set -euo pipefail
source "$(dirname "$0")/common.sh"
need_tree
if [ -z "${BLOBS_URL:-}" ]; then
  [ "${1:-}" = --if-needed ] || echo "Nothing to do: the proprietary files of the $NAME come with ./los sync."
  exit 0
fi
cd "$LOS_TREE"
mkdir -p "$STATE"
want=$({ echo "$BLOBS_SHA256"; cat $BLOBS_LISTS; } | sha256sum | cut -c1-16)
have=1; for d in $BLOBS_DIRS; do compgen -G "$d/*" >/dev/null || have=; done
if [ "${1:-}" = --if-needed ]; then
  [ -z "$have" ] || [ -s "$STATE/blobs" ] || echo "$want" > "$STATE/blobs"   # extracted before ./los existed
  [ -z "$have" ] || [ "$(cat "$STATE/blobs")" != "$want" ] || exit 0
  shift
fi

zip=${1:-}
if [ -z "$zip" ]; then
  zip=$LOS_HOME/downloads/${BLOBS_FILE:?}
  mkdir -p "$LOS_HOME/downloads"
  if [ ! -f "$zip" ]; then
    log "downloading $BLOBS_FILE (proprietary files of the phone)"
    bar=-sS; [ ! -t 2 ] || bar=-#
    curl -fL $bar -C - --retry 3 -o "$zip.part" "$BLOBS_URL" || die "download failed. Run ./los sync again; it continues where it stopped.
  Or get $BLOBS_FILE yourself and run: ./los blobs <zip>"
    mv "$zip.part" "$zip"
  fi
fi
[ -f "$zip" ] || die "no such file: $zip"
zip=$(readlink -f "$zip")
echo "$BLOBS_SHA256  $zip" | sha256sum -c --quiet 2>/dev/null \
  || die "$zip is damaged or a different version. Needed: $BLOBS_FILE, SHA-256 $BLOBS_SHA256. Delete it and try again."

log "extracting the proprietary files"
mkdir -p "$LOGS"
for d in $BLOBS_DIRS; do
  mkdir -p "$d"; find "./${d:?}" -mindepth 1 -delete
done
(cd "$BLOBS_EXTRACT" && ./extract-files.py "$zip") > "$LOGS/blobs.log" 2>&1 \
  || { tail -20 "$LOGS/blobs.log"; die "extraction failed, see $LOGS/blobs.log"; }
echo "$want" > "$STATE/blobs"
log "$(find $BLOBS_DIRS -type f | wc -l) files"
