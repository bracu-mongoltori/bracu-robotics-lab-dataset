#!/usr/bin/env bash
# stitch.sh - join a bag's downloaded parts back into its .mcap file and verify it.
#
#   bash stitch.sh [--keep-parts] [CATEGORY | BAG_DIR ...]
#
#   CATEGORY   stereo, rgbd or alternating (all bags in dataset/d435i/<CATEGORY>/)
#   BAG_DIR    a single bag folder, e.g. dataset/d435i/stereo/d435i_..._run1
#   (nothing)  every bag in dataset/d435i/
#
# Each bag folder holds PARTS (sha256, size and name of every part), SHA256SUMS (checksums
# of the original .mcap and metadata.yaml) and metadata.yaml. Put the downloaded
# <bag>_0.mcap_part_N files in the bag folder, or let download.sh do it, then run this.
# Parts are deleted once the bag is verified, unless --keep-parts is given.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
KEEP=0
args=()
for a in "$@"; do
    case "$a" in
        --keep-parts) KEEP=1 ;;
        -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) args+=("$a") ;;
    esac
done

bag_dirs() {   # resolve arguments to bag folders
    if [ ${#args[@]} -eq 0 ]; then
        find "$ROOT/dataset" -name PARTS -printf '%h\n' | sort
        return
    fi
    for a in "${args[@]}"; do
        if [ -f "$a/PARTS" ]; then (cd "$a" && pwd)
        elif [ -d "$ROOT/dataset/d435i/$a" ]; then find "$ROOT/dataset/d435i/$a" -name PARTS -printf '%h\n' | sort
        else echo "unknown category or bag folder: $a (use stereo, rgbd or alternating)" >&2; exit 1
        fi
    done
}

bag_ok() {    # the .mcap and metadata.yaml match SHA256SUMS
    (cd "$1" && sha256sum -c --quiet --status SHA256SUMS 2>/dev/null)
}

stitch_one() {
    local dir=$1 name mcap fail=0
    name=$(basename "$dir")
    mcap=$(awk '/\.mcap$/ {print $2}' "$dir/SHA256SUMS")
    if [ -f "$dir/$mcap" ] && bag_ok "$dir"; then
        echo "== $name: already complete and verified"
        return 0
    fi
    echo "== $name: checking parts"
    while read -r sum size part; do
        if [ ! -f "$dir/$part" ]; then echo "   MISSING $part" >&2; fail=1; continue; fi
        if [ "$(stat -c %s "$dir/$part")" != "$size" ]; then echo "   INCOMPLETE $part (expected $size bytes)" >&2; fail=1; continue; fi
        if [ "$(sha256sum "$dir/$part" | cut -d' ' -f1)" != "$sum" ]; then echo "   CORRUPT $part (checksum mismatch)" >&2; fail=1; fi
    done < "$dir/PARTS"
    if [ $fail -ne 0 ]; then
        echo "   cannot stitch $name: fix the parts above (download.sh re-fetches them)" >&2
        return 1
    fi
    echo "   joining $(wc -l < "$dir/PARTS") parts into $mcap"
    awk '{print $3}' "$dir/PARTS" | (cd "$dir" && xargs -d '\n' cat) > "$dir/$mcap.tmp"
    mv "$dir/$mcap.tmp" "$dir/$mcap"
    if bag_ok "$dir"; then
        echo "   verified: identical to the original recording"
        if [ $KEEP -eq 0 ]; then
            awk '{print $3}' "$dir/PARTS" | (cd "$dir" && xargs -d '\n' rm -f --)
            echo "   parts removed"
        fi
    else
        echo "   CHECKSUM MISMATCH after joining $name" >&2
        return 1
    fi
}

status=0
while read -r dir; do
    stitch_one "$dir" || status=1
done < <(bag_dirs)
[ $status -eq 0 ] && echo "Done. Play a bag with: ros2 bag play <bag folder>" || { echo "Some bags are not complete; see above." >&2; exit 1; }
