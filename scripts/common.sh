# Shared by all scripts: settings, messages, small helpers. Sourced, not run.

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$ROOT/device.conf"
[ ! -f "$ROOT/los.conf" ] || source "$ROOT/los.conf"
LOS_HOME=${LOS_HOME:-$HOME/lineage-$DEVICE}
LOS_TREE=${LOS_TREE:-$LOS_HOME/tree}
LOS_BUILDS=${LOS_BUILDS:-$LOS_HOME/builds}
LOS_SYNC_JOBS=${LOS_SYNC_JOBS:-8}
LOS_DEPTH=${LOS_DEPTH:-1}
LOS_REFERENCE=${LOS_REFERENCE:-}
LOS_MANIFEST=${LOS_MANIFEST:-https://github.com/LineageOS/android.git}
BRANCH=lineage-$VERSION
KEYS=$LOS_TREE/vendor/lineage-priv/keys
LOGS=$LOS_HOME/logs
STATE=$LOS_HOME/state

# repo, installed by scripts/setup.sh
export PATH=$LOS_HOME/tools:$HOME/bin:$PATH

# git am needs a committer; the author of each patch is kept
export GIT_COMMITTER_NAME=${GIT_COMMITTER_NAME:-los-custom}
export GIT_COMMITTER_EMAIL=${GIT_COMMITTER_EMAIL:-los-custom@localhost}

die() { echo "ERROR: $*" >&2; exit 1; }
log() { echo "[$(date +%T)] $*"; }

need_tree() {
  [ -f "$LOS_TREE/build/envsetup.sh" ] || die "no LineageOS sources in $LOS_TREE. Run: ./los sync"
}

# Patch directories: patches/<name>/ with the patches and BASE.txt
base_field() { sed -n "s/^$2: //p" "$1/BASE.txt"; }

patched_repos() {  # "<path> <patch directory>" for every repository with patches
  local d
  for d in "$ROOT"/patches/*/; do
    ! compgen -G "$d*.patch" >/dev/null || echo "$(base_field "${d%/}" path) ${d%/}"
  done
}

patches_hash() { cat "$1"/*.patch | sha256sum | cut -c1-16; }

g() { local p=$1; shift; git -C "$LOS_TREE/$p" "$@"; }      # git in a repository of the sources

# Newest downloaded commit of a repository (repo keeps it in this ref)
upstream_rev() { g "$1" rev-parse -q --verify "refs/remotes/m/$BRANCH^{commit}"; }

# Commit that the patches of a repository sit on. It is remembered by scripts/sync.sh, because
# ./los update --check downloads newer commits without putting them into the sources.
base_rev() {
  g "$1" config --local los.base || g "$1" merge-base HEAD "refs/remotes/m/$BRANCH" 2>/dev/null
}

# HEAD is what scripts/apply.sh or export-patches.sh left behind
is_known() { [ "$(g "$1" rev-parse HEAD)" = "$(g "$1" config --local los.head)" ]; }

# Repositories that matter for the ROM. lineage/ holds the website, statistics and lists of LineageOS;
# some of them change twice a day and would cause a useless build every time.
rom_repos() { awk '!/^lineage\// || $0 == "lineage/scripts"' "$LOS_TREE/.repo/project.list"; }

sources_hash() {  # changes when anything that goes into a build changes
  local p
  { (cd "$ROOT" && find patches device.conf local_manifest.xml -type f -print0 | sort -z | xargs -0 sha256sum)
    while read -r p; do
      [ ! -e "$LOS_TREE/$p/.git" ] || echo "$p $(g "$p" config --local los.base || g "$p" rev-parse HEAD)"
    done < <(rom_repos); } | sha256sum | cut -c1-16
}

last_build() { cat "$STATE/last-build" 2>/dev/null || true; }

ota_field() { unzip -p "$1"/lineage-*.zip META-INF/com/android/metadata 2>/dev/null | sed -n "s/^$2=//p"; }
