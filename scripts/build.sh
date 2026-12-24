#!/usr/bin/env bash
# Build and sign the ROM.
#
# Usage: scripts/build.sh                 the whole ROM; the result goes to $LOS_BUILDS
#        scripts/build.sh <module>...     only these modules, e.g. Settings
set -eo pipefail
source "$(dirname "$0")/common.sh"
need_tree
cd "$LOS_TREE"
unset OUT_DIR OUT     # variables of the Android build; the results are expected in out/
mkdir -p "$LOGS" "$STATE" "$LOS_BUILDS"

# everything that can stop the build is checked before the hours of work
[ -s "$KEYS/releasekey.pk8" ] || die "no signing keys. Run: ./los keys"
for k in ${EXTRA_KEYS:-}; do
  [ -s "$KEYS/$k.pk8" ] || die "the key '$k' is missing in $KEYS. Create it: cd $KEYS && ./make_key.sh $k"
done
for d in ${BLOBS_DIRS:-}; do
  compgen -G "$d/*" >/dev/null || die "the proprietary files are missing. Run: ./los blobs"
done
"$ROOT/scripts/apply.sh"
# commits in other repositories (another project in the same tree) would end up in the ROM unnoticed
ours=$(patched_repos | cut -d' ' -f1)
other=$(while read -r p; do
  [ -e "$p/.git" ] && ! grep -qxF "$p" <<<"$ours" || continue
  up=$(upstream_rev "$p") || continue
  [ "$(g "$p" rev-parse HEAD)" = "$up" ] || g "$p" merge-base --is-ancestor HEAD "$up" 2>/dev/null \
    || [ -f "$(g "$p" rev-parse --path-format=absolute --git-path shallow)" ] || echo "  $p"
done < .repo/project.list)
[ -z "$other" ] || die "these repositories carry commits that belong neither to LineageOS nor to this project:
$other
  Save them with ./los export <repository>, or go back with ./los sync"
free=$(df -BG --output=avail "$LOS_TREE" | tail -1 | tr -dc 0-9)
[ -d out/target ] || [ "$free" -ge 120 ] || echo "WARNING: only $free GB of free disk space; the first build takes about 120 GB"

if command -v ccache >/dev/null; then
  export USE_CCACHE=1 CCACHE_EXEC=$(command -v ccache) CCACHE_DIR=${CCACHE_DIR:-$HOME/.ccache}
  mkdir -p "$CCACHE_DIR"     # must exist, the build sandbox cannot create it
fi
L=$LOGS/build-$(date +%Y%m%d-%H%M).log
source build/envsetup.sh >/dev/null
breakfast "$DEVICE" userdebug > "$L" 2>&1 || { tail -20 "$L"; die "the build does not know the phone, see $L"; }

run() {  # m with short output: errors and the progress once a minute
  log "building $1 (details: $L)"
  m "$@" 2>&1 | tee -a "$L" \
    | awk '/(^|: )(fatal )?error: |^FAILED:|#### / {print; fflush(); next}
           /^\[ *[0-9]+% [0-9]+\// && systime() - t >= 60 {sub(/\].*/, "]"); print; t = systime(); fflush()}' || true
  grep -qa "build completed successfully" "$L" \
    || die "the build failed. The reason is near the first 'error:' or 'FAILED:' in $L"
}

O=out/target/product/$DEVICE
if [ $# -gt 0 ]; then
  run "$@"
  echo "The results are in $LOS_TREE/$O"
  exit 0
fi
hash=$(sources_hash)
[ -d "$O/system" ] || echo "The first build takes 1 to 6 hours, later ones 10 to 40 minutes."
run bacon

zip=$(stat -c '%Y %n' "$O"/lineage-"$VERSION"-*-"$DEVICE".zip | sort -k1,1n -k2 | tail -1 | cut -d' ' -f2)
fp() { openssl x509 -noout -fingerprint -sha256; }
[ "$(unzip -p "$zip" META-INF/com/android/otacert | fp)" = "$(fp < "$KEYS/releasekey.x509.pem")" ] \
  || die "$zip is not signed with your key: the phone would refuse it"
B=$LOS_BUILDS/$DEVICE-$(date +%Y%m%d)     # not OUT: that is a variable of the Android build
[ ! -e "$B" ] || B=$B-$(date +%H%M)
mkdir -p "$B/revisions"
log "copying to $B"
cp "$zip" "$B/"                           # not a link: the next build overwrites the file in out/
for i in ${IMAGES:-}; do cp "$O/$i" "$B/"; done
(cd "$B" && sha256sum *.zip ${IMAGES:-} > SHA256SUMS)
base=$(mktemp)
while read -r p d; do echo "$p $(base_rev "$p")"; done < <(patched_repos) > "$base"
repo manifest -r --suppress-upstream-revision 2>>"$L" \
  | python3 "$ROOT/scripts/snapshot.py" "$ROOT/local_manifest.xml" "$base" "$B/revisions" 2>>"$L" \
  || { rm -rf "${B:?}/revisions"; echo "WARNING: the build is fine, but its revisions could not be saved for ./los tested, see $L"; }
rm -f "$base"
echo "$hash" > "$STATE/built"
echo "$B" > "$STATE/last-build"

log "finished: LineageOS $VERSION, security patch $(ota_field "$B" post-security-patch-level)"
ls -lh "$B" | awk 'NR > 1 {print "  " $5 "\t" $9}'
echo
echo "First installation (erases the phone): docs/INSTALL.md"
echo "Update: start recovery, Apply update -> Apply from ADB, then"
echo "  adb sideload $B/$(basename "$zip")"
