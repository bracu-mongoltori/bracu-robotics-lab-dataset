#!/usr/bin/env bash
# download.sh - fetch the bags from the GitHub release into dataset/d435i/, verify and stitch them.
#
#   bash download.sh [--keep-parts] [CATEGORY ...]
#
#   CATEGORY   stereo, rgbd or alternating; nothing = all three (about 18 GB)
#
# For each bag folder (dataset/d435i/<CATEGORY>/<bag>/) this downloads the parts listed in
# its PARTS file from the release, resuming interrupted downloads and re-fetching any part
# whose checksum is wrong, then runs stitch.sh to rebuild and verify the .mcap. Bags that are
# already complete are skipped, so it is safe to run again. Needs curl and sha256sum.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
RELEASE_URL=${RELEASE_URL:-https://github.com/bracu-mongoltori/bracu-robotics-lab-dataset/releases/download/v1.0}
KEEP=()
cats=()
for a in "$@"; do
    case "$a" in
        --keep-parts) KEEP=(--keep-parts) ;;
        -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        stereo|rgbd|alternating) cats+=("$a") ;;
        *) echo "unknown argument: $a (use stereo, rgbd, alternating or --keep-parts)" >&2; exit 1 ;;
    esac
done
[ ${#cats[@]} -eq 0 ] && cats=(stereo rgbd alternating)
command -v curl >/dev/null || { echo "curl is required" >&2; exit 1; }

dirs=()
for c in "${cats[@]}"; do
    while read -r d; do dirs+=("$d"); done < <(find "$ROOT/dataset/d435i/$c" -name PARTS -printf '%h\n' | sort)
done

# rough disk-space check: parts plus the joined bag of every bag still to fetch
need=0
for d in "${dirs[@]}"; do
    (cd "$d" && sha256sum -c --quiet --status SHA256SUMS 2>/dev/null) && continue
    s=$(awk '{t += $2} END {print t}' "$d/PARTS"); need=$((need + 2 * s))
done
free=$(( $(df -Pk "$ROOT" | awk 'NR==2 {print $4}') * 1024 ))
if [ "$need" -gt "$free" ]; then
    printf 'Not enough disk space: need about %.1f GB, have %.1f GB free.\n' "$(echo "$need / 1000000000" | awk '{print $1/1}')" "$(awk -v f=$free 'BEGIN{print f/1e9}')" >&2
    exit 1
fi

fetch_part() {   # fetch_part DIR SHA SIZE NAME
    local dir=$1 sum=$2 size=$3 part=$4 try
    for try in 1 2 3; do
        if [ -f "$dir/$part" ] && [ "$(stat -c %s "$dir/$part")" = "$size" ]; then
            [ "$(sha256sum "$dir/$part" | cut -d' ' -f1)" = "$sum" ] && return 0
            echo "   $part: checksum wrong, downloading again" >&2
            rm -f -- "${dir:?}/${part:?}"
        fi
        echo "   downloading $part"
        curl -fL --progress-bar --retry 5 --retry-delay 5 -C - -o "$dir/$part" "$RELEASE_URL/$part" || true
    done
    echo "   FAILED to download $part" >&2
    return 1
}

status=0
for d in "${dirs[@]}"; do
    name=$(basename "$d")
    if (cd "$d" && sha256sum -c --quiet --status SHA256SUMS 2>/dev/null); then
        echo "== $name: already complete and verified"
        continue
    fi
    echo "== $name ($(basename "$(dirname "$d")"))"
    ok=1
    while read -r sum size part; do
        fetch_part "$d" "$sum" "$size" "$part" || ok=0
    done < "$d/PARTS"
    if [ $ok -eq 1 ]; then
        bash "$ROOT/stitch.sh" "${KEEP[@]}" "$d" | grep -v '^Done\.' || status=1
    else
        status=1
    fi
done
if [ $status -eq 0 ]; then
    echo "All requested bags are ready. Play one with: ros2 bag play dataset/d435i/<category>/<bag folder>"
else
    echo "Some bags are not complete; run download.sh again to resume." >&2
    exit 1
fi
