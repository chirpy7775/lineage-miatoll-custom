#!/usr/bin/env bash
# Keeps this repository and the build host in step. Runs on the machine holding this repository.
#   bash tools/host-sync.sh push   - copy setup/ and patches/ to the build host ($REMOTE_DIR)
#   bash tools/host-sync.sh pull   - run setup/export-patches.sh on the build host and copy
#                                    patches/ and setup/manifest-snapshot.xml back here
# Settings (environment or tools/host-sync.conf, which is not tracked by git):
#   HOST=user@build-host     required
#   REMOTE_DIR=...           directory on the build host (default: lineage-miatoll-custom)
#   SSH_CMD=...              ssh command or wrapper (default: ssh)
#   AUTHOR_FROM=regex        commit identities to replace in pulled patches, e.g. 'me <me@localhost>'
#   AUTHOR_TO='name <mail>'  replacement identity
#   DROP_TRAILERS=regex      commit message lines to drop from pulled patches
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$HERE/tools/host-sync.conf" ] && . "$HERE/tools/host-sync.conf"
: "${HOST:?set HOST=user@build-host (or put it in tools/host-sync.conf)}"
REMOTE_DIR=${REMOTE_DIR:-lineage-miatoll-custom}
SSH_CMD=${SSH_CMD:-ssh}
export RSYNC_RSH=$SSH_CMD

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
    if drop:
        new = re.sub(r'\n(%s)[^\n]*' % drop, '', new).rstrip('\n') if re.search(r'\n(%s)' % drop, new) else new
    if new != head:
        f.write_text(new + body, encoding='utf-8', errors='surrogateescape')
PY
}

case "${1:-}" in
  push)
    rsync -a --delete "$HERE/setup" "$HERE/patches" "$HOST:$REMOTE_DIR/"
    echo "setup/ and patches/ copied to $HOST:$REMOTE_DIR"
    ;;
  pull)
    rsync -a --delete "$HERE/setup" "$HOST:$REMOTE_DIR/"
    $SSH_CMD "$HOST" "bash $REMOTE_DIR/setup/export-patches.sh"
    rsync -a --delete "$HOST:$REMOTE_DIR/patches/" "$HERE/patches/"
    if [ -f "$HERE/setup/manifest-snapshot.xml" ]; then
      rsync -a "$HOST:$REMOTE_DIR/setup/manifest-snapshot.xml" "$HERE/setup/"
    fi
    clean_patches
    git -C "$HERE" status --short | head -40
    echo "Review and commit: git -C $HERE add -A && git -C $HERE commit"
    ;;
  *) sed -n '2,13p' "$0"; exit 1;;
esac
