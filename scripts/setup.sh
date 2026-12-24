#!/usr/bin/env bash
# Check that this computer can build LineageOS and install what is missing.
#
# Usage: scripts/setup.sh [--check]
#   --check  only report, install nothing
#
# System packages are installed with apt (sudo asks for your password). repo goes into
# $LOS_HOME/tools and does not touch the rest of the system.
set -euo pipefail
source "$(dirname "$0")/common.sh"

CHECK=; [ "${1:-}" != --check ] || CHECK=1
bad=0; ok() { echo "  ok    $*"; }; warn() { echo "  WARN  $*"; }; miss() { echo "  MISS  $*"; bad=1; }

echo "Computer"
[ "$(uname -sm)" = "Linux x86_64" ] && ok "Linux x86_64" || die "Android builds only on 64-bit x86 Linux"
ram=$(awk '/MemTotal/ {print int($2/1000/1000)}' /proc/meminfo)
swap=$(awk '/SwapTotal/ {print int($2/1000/1000)}' /proc/meminfo)
if [ "$ram" -ge 31 ]; then ok "RAM $ram GB"
else warn "RAM $ram GB, swap $swap GB: 32 GB of RAM are recommended; with less the build may be killed"; fi
mkdir -p "$LOS_HOME"
free=$(df -BG --output=avail "$LOS_HOME" | tail -1 | tr -dc 0-9)
if [ -d "$LOS_TREE/build" ]; then
  [ "$free" -ge 30 ] && ok "free disk space in $LOS_HOME: $free GB" || warn "only $free GB free in $LOS_HOME"
else
  [ "$free" -ge 400 ] && ok "free disk space in $LOS_HOME: $free GB" \
    || warn "only $free GB free in $LOS_HOME; sources and build take about 400 GB (set LOS_HOME in los.conf to use another disk)"
fi
if [ "$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2>/dev/null || echo 0)" = 1 ]; then
  warn "Ubuntu blocks the sandbox that the build uses; the build works without it. To allow it:"
  echo "          echo kernel.apparmor_restrict_unprivileged_userns=0 | sudo tee /etc/sysctl.d/60-userns.conf && sudo sysctl --system"
fi

echo "Packages"
# the list of the LineageOS wiki, then what the scripts of this project use, then adb for the phone
PKGS="bc bison build-essential ccache curl flex g++-multilib gcc-multilib git git-lfs gnupg gperf
  imagemagick protobuf-compiler python3-protobuf lib32readline-dev lib32z1-dev libdw-dev libelf-dev
  libsdl1.2-dev libssl-dev libxml2-dev libxml2-utils lz4 lzop pngcrush rsync schedtool
  squashfs-tools xsltproc zip zlib1g-dev
  python3 openssl unzip libncurses-dev adb fastboot"
if command -v apt-get >/dev/null && command -v dpkg-query >/dev/null; then
  need=
  for p in $PKGS; do
    case $p in adb|fastboot) ! command -v $p >/dev/null || continue ;; esac
    dpkg-query -W -f='${Status}\n' "$p" 2>/dev/null | grep -q "install ok installed" || need="$need $p"
  done
  if [ -z "$need" ]; then ok "all installed"
  elif [ -n "$CHECK" ]; then miss "not installed:$need"
  else
    echo "  installing:$need"
    sudo apt-get update && sudo apt-get install -y $need
    ok "installed"
  fi
else
  warn "not a Debian/Ubuntu system. Install the equivalents of these packages yourself:"
  echo $PKGS | fold -s -w 80 | sed 's/^/          /'
fi

echo "Tools"
if command -v repo >/dev/null; then ok "repo"
elif [ -n "$CHECK" ]; then miss "repo"
else
  mkdir -p "$LOS_HOME/tools"
  curl -fsS -o "$LOS_HOME/tools/repo.tmp" https://storage.googleapis.com/git-repo-downloads/repo
  chmod +x "$LOS_HOME/tools/repo.tmp" && mv "$LOS_HOME/tools/repo.tmp" "$LOS_HOME/tools/repo"
  ok "repo (installed in $LOS_HOME/tools)"
fi
if [ -z "$CHECK" ]; then
  git config --global --get filter.lfs.process >/dev/null || git lfs install --skip-repo >/dev/null
  C=${CCACHE_DIR:-$HOME/.ccache}
  if [ ! -f "$C/ccache.conf" ]; then mkdir -p "$C"; CCACHE_DIR=$C ccache -M 50G >/dev/null; ok "ccache: 50 GB in $C"; fi
fi

echo
[ "$bad" = 0 ] || { echo "Something is missing: run ./los setup"; exit 1; }
echo "Ready. Next: ./los sync"
