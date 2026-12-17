#!/usr/bin/env bash
# Build LineageOS 24 for miatoll (release-keys from vendor/lineage-priv/keys).
# Usage: bash build.sh            - full ROM zip (m bacon)
#        bash build.sh <targets>  - only these modules, e.g. `bash build.sh Settings`
T=${T:-$HOME/android/lineage-miatoll}
export PATH=~/bin:$PATH USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache CCACHE_DIR=$HOME/.ccache
cd "$T" || exit 1
source build/envsetup.sh
breakfast miatoll userdebug
start=$(date +%s)
if [ $# -gt 0 ]; then m "$@" -j"$(nproc)"; else m bacon -j"$(nproc)"; fi
rc=$?
echo "=== BUILD EXIT=$rc, $(( ($(date +%s)-start)/60 )) min"
[ $# -gt 0 ] || ls -la out/target/product/miatoll/lineage-*.zip 2>/dev/null
exit $rc
