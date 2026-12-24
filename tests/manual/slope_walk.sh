#!/usr/bin/env bash
# Walks a fetcher over real slopes and bumps (slope_walk.gd), prints what it
# measured and, given a folder, films it from the side into strips to look at.
#
#   tests/manual/slope_walk.sh [OUT_FOLDER] [--slopes=0,20] [--speeds=1.4]
#
# SCENE=slope_poses shows its held poses there instead.
# Films need xvfb-run and ffmpeg. OUT_FOLDER must be an absolute path.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
scene="res://tests/manual/${SCENE:-slope_walk}.tscn"
if [[ "${1:-}" != /* ]]; then
	exec godot --headless --path "$root" --fixed-fps 60 "$scene" -- "$@"
fi
out="$1"
shift
mkdir -p "$out"
rm -f "$out"/*.jpg
xvfb-run -a -s "-screen 0 960x540x24" timeout "${LIMIT:-900}" godot --path "$root" \
	--rendering-method gl_compatibility --resolution "${SIZE:-480x270}" --fixed-fps 60 \
	"$scene" -- "--stills=$out" "$@" 2>&1 | tee "$out/log.txt" | grep -E "^slope:|ERROR" || true
for name in $(ls "$out" | grep -E "_[0-9]{3}\.jpg$" | sed -E 's/_[0-9]{3}\.jpg$//' | sort -u); do
	ffmpeg -v error -y -pattern_type glob -i "$out/${name}_*.jpg" -frames:v 1 \
		-vf "tile=${TILE:-4x2}" -q:v 3 "$out/strip_$name.jpg"
done
