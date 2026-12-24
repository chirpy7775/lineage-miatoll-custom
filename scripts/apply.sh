#!/usr/bin/env bash
# Put the patches from patches/ on the synced sources.
#
# Usage: scripts/apply.sh [--reset]
#        scripts/apply.sh --test
#        scripts/apply.sh --check-clean
#
# Every patched repository ends up as: the synced commit + the patches of this project as commits
# on top. Running it again does nothing if that is already the case; a changed patch is replaced
# by its new version.
#
#   --reset        also replace commits that are not in patches/ (they stay reachable under a tag
#                  los-custom-backup-<time> in that repository)
#   --test         only try whether the patches fit the newest downloaded LineageOS; changes nothing
#   --check-clean  only check that no repository has commits or edits that are not in patches/
#
# What was applied is remembered in the git config of each repository (los.base, los.patches,
# los.head), and the list of patched repositories in .repo/los-patched: if a patch directory is
# deleted from this project, its repository goes back to the original commit.
set -euo pipefail
source "$(dirname "$0")/common.sh"
need_tree
MODE=${1:-}
case $MODE in ""|--reset|--test|--check-clean) ;; *) die "unknown option $MODE" ;; esac
LIST=$LOS_TREE/.repo/los-patched
todo=$(patched_repos)

have_base() {  # a 3-way merge needs the files that the patches were made on
  local base; base=$(base_field "$2" base)
  g "$1" cat-file -e "$base^{commit}" 2>/dev/null && return 0
  g "$1" fetch -q --depth 1 "$(base_field "$2" upstream)" "$base" 2>/dev/null
}

if [ "$MODE" = --test ]; then
  failed=
  while read -r path d <&3; do
    [ -e "$LOS_TREE/$path/.git" ] || continue
    new=$(upstream_rev "$path")
    if is_known "$path" && [ "$new" = "$(base_rev "$path")" ] \
        && [ "$(g "$path" config --local los.patches)" = "$(patches_hash "$d")" ]; then
      echo "  ok        $path (nothing new)"; continue
    fi
    have_base "$path" "$d" || true
    idx=$(mktemp); res=ok
    GIT_INDEX_FILE=$idx g "$path" read-tree "$new"
    for f in "$d"/*.patch; do
      GIT_INDEX_FILE=$idx g "$path" apply --cached --3way "$f" >/dev/null 2>&1 \
        || { res=$(basename "$f"); failed=1; break; }
    done
    rm -f "$idx"
    [ "$res" = ok ] && echo "  ok        $path" || echo "  CONFLICT  $path: $res"
  done 3<<<"$todo"
  [ -z "$failed" ]; exit
fi

old=$(cat "$LIST" 2>/dev/null || true)
[ "$MODE" = --check-clean ] || { echo "$todo" | cut -d' ' -f1; echo "$old"; } | sort -u | sed '/^$/d' > "$LIST"
for path in $old; do
  grep -q "^$path " <<<"$todo" || todo="$todo
$path -"
done

failed=
while read -r path d <&3; do
  [ -n "$path" ] || continue
  # a repository that this project has just added is downloaded by the sync that follows
  [ "$MODE" != --check-clean ] || [ -e "$LOS_TREE/$path/.git" ] || continue
  [ -e "$LOS_TREE/$path/.git" ] || die "$path is not in the sources. LineageOS moved or removed it: see docs/MAINTAINING.md"
  [ ! -d "$(g "$path" rev-parse --path-format=absolute --git-path rebase-apply)" ] \
    || die "$path: a patch is half applied. Finish it (git am --continue) or drop it (git am --abort)."
  want=none; [ "$d" = - ] || want=$(patches_hash "$d")
  head=$(g "$path" rev-parse HEAD)
  rev=$(base_rev "$path") || die "$path: cannot find the commit it was synced to. Run: ./los sync"
  known=; ! is_known "$path" || known=1
  clean=; [ -n "$(g "$path" status --porcelain --untracked-files=no)" ] || clean=1

  if [ "$MODE" = --check-clean ]; then
    if [ -z "$clean" ]; then echo "$path: uncommitted changes"; failed=1
    elif [ -z "$known" ] && [ "$head" != "$rev" ]; then echo "$path: commits that are not in patches/"; failed=1; fi
    continue
  fi

  if [ -n "$known" ] && [ "$want" = "$(g "$path" config --local los.patches)" ]; then
    echo "== $path: already patched"
    continue
  fi
  [ -n "$clean" ] || die "$path has uncommitted changes. Commit them and run ./los export, or undo them."
  if [ "$head" != "$rev" ]; then
    if [ -z "$known" ]; then
      [ "$MODE" = --reset ] || die "$path has commits that are not in patches/.
  Keep them:  ./los export      (saves them as patches)
  Drop them:  ./los patch --reset"
      g "$path" tag "los-custom-backup-$(date +%Y%m%d-%H%M%S)" "$head"
    fi
    g "$path" checkout -q --detach "$rev"
  fi
  g "$path" config --local los.base "$rev"

  if [ "$want" = none ]; then
    for k in base patches head; do g "$path" config --local --unset los.$k || true; done
    sed -i "\\#^$path\$#d" "$LIST"
    echo "== $path: no patches any more, back to the original"
    continue
  fi
  echo "== $path: applying $(ls "$d"/*.patch | wc -l) patch(es)"
  have_base "$path" "$d" || true
  g "$path" am -q --3way "$d"/*.patch || die "$path: a patch does not fit this LineageOS.
  1. cd $LOS_TREE/$path && git status        shows the conflicting files; edit them, then: git add <files>
  2. git am --continue             repeat 1 and 2 until all patches are in
  3. ./los export $path
                                   saves the adapted patches in this project
  4. ./los patch                   continues with the other repositories
  More about it: docs/MAINTAINING.md"
  g "$path" config --local los.patches "$want"
  g "$path" config --local los.head "$(g "$path" rev-parse HEAD)"
done 3<<<"$todo"

if [ "$MODE" = --check-clean ] && [ -n "$failed" ]; then
  die "the sources have changes that exist only there and would be lost.
  Keep them:  commit them, then ./los export
  Drop them:  ./los patch --reset (commits), git checkout . (uncommitted edits)"
fi
