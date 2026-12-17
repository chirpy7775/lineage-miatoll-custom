#!/usr/bin/env bash
# Export our commits from the build tree as patch series into ../patches (one directory per
# repository, with BASE.txt). This is the backup: patches + setup/ + upstream sources are enough
# to rebuild the ROM (see 02/03/04).
#  - LineageOS repositories: our commits on top of the merge-base with m/lineage-24.0;
#  - forks from local_manifests/miatoll.xml: our commits on top of the pinned revision.
# Usage: bash export-patches.sh [~/android/lineage-miatoll]
set -euo pipefail
T=${1:-${T:-$HOME/android/lineage-miatoll}}
S=$(cd "$(dirname "$0")" && pwd)
OUT=$(cd "$S/.." && pwd)/patches
REV=lineage-24.0
export PATH=$HOME/bin:$PATH
PATCHED=(frameworks/base frameworks/av packages/apps/Settings lineage-sdk hardware/nxp/nfc system/zygote)

# path|revision|upstream branch|fetch url for every pinned fork in the local manifest
mapfile -t FORKS < <(python3 - "$S/local_manifests/miatoll.xml" <<'PY'
import sys, xml.etree.ElementTree as ET
r = ET.parse(sys.argv[1]).getroot()
remotes = {e.get('name'): e.get('fetch') for e in r.iter('remote')}
for p in r.iter('project'):
    rev = p.get('revision')
    if rev and len(rev) == 40:
        up = (p.get('upstream') or '').replace('refs/heads/', '')
        print('|'.join([p.get('path'), rev, up, remotes[p.get('remote')] + '/' + p.get('name')]))
PY
)

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export_repo() {   # path base url branch [ref]
  local p=$1 base=$2 url=$3 br=$4 ref=${5:-HEAD} d=$TMP/${1//\//_}
  [ -z "$(git -C "$T/$p" status --porcelain --untracked-files=no)" ] || { echo "UNCOMMITTED changes in $p"; exit 1; }
  git -C "$T/$p" cat-file -e "$base^{commit}" 2>/dev/null || { echo "$p: base $base is missing"; exit 1; }
  mkdir -p "$d"
  git -C "$T/$p" format-patch -q --no-signature -o "$d" "$base..$ref"
  printf 'path: %s\nupstream: %s\nbranch: %s\nbase: %s\n' "$p" "$url" "$br" "$base" > "$d/BASE.txt"
  printf '  %-34s %3s patches on %s\n' "$p" "$(find "$d" -name '*.patch' | wc -l)" "${base:0:12}"
}

# Our commits live on branch $REV
for p in "${PATCHED[@]}"; do
  base=$(git -C "$T/$p" merge-base "refs/heads/$REV" m/$REV)
  url=$(git -C "$T/$p" config --get "remote.$(git -C "$T/$p" remote | head -1).url")
  export_repo "$p" "$base" "$url" "$REV" "refs/heads/$REV"
done
for f in "${FORKS[@]}"; do
  IFS='|' read -r p base br url <<<"$f"
  export_repo "$p" "$base" "$url" "$br"
done

# Snapshot of the LineageOS manifest the patches are based on: patched repositories at their
# base revision, projects of the build host's own local manifest left out.
if ( cd "$T" && repo manifest -r --suppress-upstream-revision -o "$TMP/full.xml" ) >/dev/null 2>&1; then
  python3 - "$TMP/full.xml" "$S/manifest-snapshot.xml" "$TMP" <<'PY'
import sys, os, glob, xml.etree.ElementTree as ET
src, dst, tmp = sys.argv[1:4]
base = {}
for b in glob.glob(os.path.join(tmp, '*', 'BASE.txt')):
    kv = dict(l.split(': ', 1) for l in open(b).read().splitlines() if ': ' in l)
    base[kv['path']] = kv['base']
tree = ET.parse(src); r = tree.getroot()
local = {'crdroid', 'swiitchoff', 'plugo', 'los'}
for p in list(r.iter('project')):
    if p.get('remote') in local:
        r.remove(p)
    elif p.get('path') in base:
        p.set('revision', base[p.get('path')])
for e in list(r.findall('remote')):
    if e.get('name') in local:
        r.remove(e)
tree.write(dst, encoding='UTF-8', xml_declaration=True)
PY
  rm -f "$TMP/full.xml"
else
  echo "(manifest-snapshot.xml not refreshed)"
fi
rm -rf "$OUT"; mv "$TMP" "$OUT"; trap - EXIT; chmod 755 "$OUT"
echo "Exported to $OUT"
