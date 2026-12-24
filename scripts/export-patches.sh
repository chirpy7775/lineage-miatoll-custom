#!/usr/bin/env bash
# Save the commits made on top of the synced sources as patches of this project.
#
# Usage: scripts/export-patches.sh [<repository path>]
#   e.g. scripts/export-patches.sh packages/apps/Settings
#   nothing: every repository that already has a directory in patches/
#
# Use it after resolving a conflict, or after committing your own change. A repository that is not
# patched yet gets a new directory in patches/. Review the result with git diff and commit it.
set -euo pipefail
source "$(dirname "$0")/common.sh"
need_tree

export_repo() {  # <path> <patch directory>
  local path=$1 d=${2:?} rev url n
  [ -e "$LOS_TREE/$path/.git" ] || die "no repository $path in the sources"
  [ ! -d "$(g "$path" rev-parse --path-format=absolute --git-path rebase-apply)" ] \
    || die "$path: finish the patch first (git am --continue)"
  rev=$(base_rev "$path") && g "$path" merge-base --is-ancestor "$rev" HEAD 2>/dev/null \
    || die "$path is not based on the synced sources. Run ./los sync first."
  n=$(g "$path" rev-list --count "$rev..HEAD")
  if [ "$n" = 0 ]; then echo "== $path: no commits on top of the original, nothing to save"; return; fi
  [ -z "$(g "$path" status --porcelain --untracked-files=no)" ] || echo "   $path: uncommitted changes are NOT saved"
  url=$(g "$path" config --get-regexp '^remote\..*\.url$' | head -1 | cut -d' ' -f2)
  mkdir -p "$d"
  find "$d" -maxdepth 1 -name '*.patch' -delete
  g "$path" format-patch -q --zero-commit --no-numbered --no-signature -o "$d" "$rev..HEAD"
  printf 'path: %s\nupstream: %s\nbase: %s\n' "$path" "${url%.git}" "$rev" > "$d/BASE.txt"
  g "$path" config --local los.base "$rev"
  g "$path" config --local los.patches "$(patches_hash "$d")"
  g "$path" config --local los.head "$(g "$path" rev-parse HEAD)"
  echo "== $path: $n patch(es) in ${d#"$ROOT"/}"
}

if [ -n "${1:-}" ]; then
  p=${1#"$LOS_TREE"/}; p=${p%/}
  export_repo "$p" "$ROOT/patches/${p//\//_}"
else
  while read -r p d <&3; do export_repo "$p" "$d"; done 3< <(patched_repos)
fi
