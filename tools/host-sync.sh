#!/usr/bin/env bash
# For working on this project on one computer and building on another. Not needed otherwise.
#
#   bash tools/host-sync.sh push   - copy this project to the build computer
#   bash tools/host-sync.sh pull   - run ./los export there and copy patches/ and tested/ back here
#
# Settings (environment or tools/host-sync.conf, which is not tracked by git):
#   HOST=user@build-host     required
#   REMOTE_DIR=...           directory on the build computer (default: the name of this one)
#   SSH_CMD=...              ssh command or wrapper (default: ssh)
#   AUTHOR_FROM=regex        commit identities to replace in pulled patches, e.g. 'me <me@localhost>'
#   AUTHOR_TO='name <mail>'  replacement identity
#   DROP_TRAILERS=regex      commit message lines to drop from pulled patches
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$HERE/tools/host-sync.conf" ] && . "$HERE/tools/host-sync.conf"
: "${HOST:?set HOST=user@build-host (or put it in tools/host-sync.conf)}"
REMOTE_DIR=${REMOTE_DIR:-$(basename "$HERE")}
SSH_CMD=${SSH_CMD:-ssh}
export RSYNC_RSH=$SSH_CMD
KEEP=(--exclude=.git --exclude=/los.conf --exclude=/tools/host-sync.conf)

clean_patches() {
  AUTHOR_FROM=${AUTHOR_FROM:-} AUTHOR_TO=${AUTHOR_TO:-} DROP_TRAILERS=${DROP_TRAILERS:-} \
  python3 - "$HERE/patches" <<'PY'
import os, re, sys, pathlib
frm, to, drop = os.environ['AUTHOR_FROM'], os.environ['AUTHOR_TO'], os.environ['DROP_TRAILERS']
for f in pathlib.Path(sys.argv[1]).rglob('*.patch'):
    s = f.read_text(encoding='utf-8', errors='surrogateescape')
    i = s.find('\n---\n')
    head, body = (s[:i], s[i:]) if i >= 0 else (s, '')
    new = head
    if frm and to:
        new = re.sub(r'^From: (%s)$' % frm, lambda m: 'From: ' + to, new, flags=re.M)
    if drop and re.search(r'\n(%s)' % drop, new):
        new = re.sub(r'\n(%s)[^\n]*' % drop, '', new).rstrip('\n')
    if new != head:
        f.write_text(new + body, encoding='utf-8', errors='surrogateescape')
PY
}

case "${1:-}" in
  push)
    rsync -a --delete "${KEEP[@]}" "$HERE/" "$HOST:$REMOTE_DIR/"
    echo "copied to $HOST:$REMOTE_DIR"
    ;;
  pull)
    rsync -a --delete "${KEEP[@]}" --exclude=/patches --exclude=/tested "$HERE/" "$HOST:$REMOTE_DIR/"
    $SSH_CMD "$HOST" "$REMOTE_DIR/los export"
    rsync -a --delete "$HOST:$REMOTE_DIR/patches/" "$HERE/patches/"
    ! $SSH_CMD "$HOST" "test -d $REMOTE_DIR/tested" || rsync -a --delete "$HOST:$REMOTE_DIR/tested/" "$HERE/tested/"
    clean_patches
    git -C "$HERE" status --short | head -40
    ;;
  *) sed -n '2,14p' "$0"; exit 1 ;;
esac
