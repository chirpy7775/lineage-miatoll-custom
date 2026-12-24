#!/usr/bin/env bash
# Download the sources or bring them up to date, then apply the patches.
#
# Usage: scripts/sync.sh             the newest LineageOS
#        scripts/sync.sh --tested    the LineageOS revisions of our last working build (tested/)
#        scripts/sync.sh --check     download only, show what is new and whether the patches fit
#        scripts/sync.sh --adapt     go on although a patch does not fit, to repair it by hand
#
# If the connection drops, run it again: finished repositories are not downloaded twice. Before
# anything in the sources changes, the patches are tried on the new version; if one does not fit,
# the sources stay as they are and can still be built.
set -euo pipefail
source "$(dirname "$0")/common.sh"
MODE=${1:-}
case $MODE in ""|--check|--tested|--adapt) ;; *) die "unknown option $MODE" ;; esac
command -v repo >/dev/null || die "repo not found, run: ./los setup"
FIRST=; [ -f "$LOS_TREE/build/envsetup.sh" ] || FIRST=1
[ -z "$FIRST" ] || [ "$MODE" != --check ] || die "no sources yet. Run: ./los sync"
mkdir -p "$LOS_TREE" "$LOGS" "$STATE"
cd "$LOS_TREE"

# patched repositories must not hold work that exists nowhere else: the sync would drop it
[ -n "$FIRST" ] || [ "$MODE" = --check ] || "$ROOT/scripts/apply.sh" --check-clean

if [ ! -e .repo/manifest.xml ]; then
  opt=(--git-lfs --no-clone-bundle)
  [ "$LOS_DEPTH" = 0 ] || opt+=(--depth="$LOS_DEPTH")
  [ -z "$LOS_REFERENCE" ] || opt+=(--reference="$LOS_REFERENCE")
  repo init -q -u "$LOS_MANIFEST" -b "$BRANCH" "${opt[@]}" </dev/null || die "repo init failed"
fi
mkdir -p .repo/local_manifests
cp "$ROOT/local_manifest.xml" ".repo/local_manifests/$DEVICE.xml"
SEL=()
if [ "$MODE" = --tested ]; then
  [ -f "$ROOT/tested/lineage.xml" ] || die "there is no tested/ in this project"
  cp "$ROOT/tested/lineage.xml" .repo/manifests/los-tested.xml; SEL=(-m los-tested.xml)
  cp "$ROOT/tested/device.xml" ".repo/local_manifests/$DEVICE.xml"
fi

# Two passes: the second one picks up what a short network failure left out. Not more, because git
# starts an interrupted repository from zero and endless retries only waste traffic.
out=$LOGS/sync.log; ok=
[ -z "$FIRST" ] || log "the first download is large and takes hours"
for pass in 1 2; do
  log "downloading, pass $pass (details: $out)"
  rc=0; repo sync -n -c -j"$LOS_SYNC_JOBS" --no-tags --no-clone-bundle --optimized-fetch \
    --retry-fetches=2 "${SEL[@]}" </dev/null >"$out" 2>&1 || rc=$?
  # repo sometimes reports success although a repository failed
  errors=$(grep -aE "^(error|fatal|GitCommandError)" "$out" | sort -u | head -20 || true)
  [ $rc != 0 ] || [ -n "$errors" ] || { ok=1; break; }
  [ -z "$errors" ] || echo "$errors"
done
[ -n "$ok" ] || [ $rc = 0 ] || die "the download failed twice. Check the connection and run the same command again. On a slow connection set LOS_SYNC_JOBS=2 in los.conf."

if [ -z "$FIRST" ]; then
  if [ "$MODE" = --check ]; then
    new=$(while read -r p; do
      [ -e "$p/.git" ] || continue
      have=$(g "$p" config --local los.base || g "$p" rev-parse HEAD)
      [ "$have" = "$(upstream_rev "$p")" ] || echo "$p"
    done < .repo/project.list)
    n=$(grep -c . <<<"$new" || true)
    echo "Repositories with something new: $n"
    head -40 <<<"$new" | sed '/^$/d; s/^/  /'; [ "$n" -le 40 ] || echo "  ..."
  fi
  echo "Do the patches fit?"
  if ! "$ROOT/scripts/apply.sh" --test; then
    [ "$MODE" = --adapt ] || die "a patch does not fit the new LineageOS. Nothing was changed in the sources.
  Wait for an update of this project (git pull), or
  repair the patch yourself: ./los sync --adapt, see docs/MAINTAINING.md"
  fi
  [ "$MODE" != --check ] || { echo "Nothing was changed. To update and build: ./los update"; exit 0; }
fi

# Patched repositories without news stay as they are: the build then has less to do again. (With
# --tested everything is put back, because repo cannot list the repositories of that manifest.)
repos=(); declare -A keep
if [ "$MODE" != --tested ]; then
  while read -r p d; do
    [ -e "$p/.git" ] && is_known "$p" && [ "$(upstream_rev "$p")" = "$(base_rev "$p")" ] && keep[$p]=1
  done < <(patched_repos)
  mapfile -t repos < <(repo list -a -p 2>/dev/null | while read -r p; do [ -n "${keep[$p]:-}" ] || echo "$p"; done)
  [ ${#repos[@]} -gt 0 ] || die "repo lists no repositories"
fi
log "putting the new files into the sources"
repo sync -l -c -j"$LOS_SYNC_JOBS" --no-tags "${SEL[@]}" "${repos[@]}" </dev/null >"$out" 2>&1 \
  || { tail -20 "$out"; die "the sources could not be updated, see $out"; }
while read -r p d; do
  [ -z "${keep[$p]:-}" ] && [ -e "$p/.git" ] || continue
  g "$p" config --local los.base "$(upstream_rev "$p")"
  g "$p" config --local --unset los.head || true
done < <(patched_repos)

for p in ${LFS_REPOS:-}; do     # large files that git keeps outside of the repository
  if g "$p" lfs ls-files | grep -q ' - '; then
    log "large files of $p"
    g "$p" lfs pull "$(g "$p" remote | head -1)"
  fi
done

"$ROOT/scripts/apply.sh"
"$ROOT/scripts/blobs.sh" --if-needed
date "+%Y-%m-%d %H:%M${MODE:+ ($MODE)}" > "$STATE/synced"
log "the sources are ready"
[ "${LOS_NEXT:-}" != no ] || exit 0      # ./los update goes on by itself
[ -s "$KEYS/releasekey.pk8" ] && echo "Next: ./los build" || echo "Next: ./los keys"
