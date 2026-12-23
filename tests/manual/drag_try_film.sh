#!/usr/bin/env bash
# Plays the drag try-out by itself, records its sound and cuts pictures of it
# into strips to look at. Only the frames it keeps are drawn.
#
#   tests/manual/drag_try_film.sh OUT_FOLDER [--act=let|run|shoot|tear|kill]
#       [--side] [--look] [--every=1.0] [--from=0] [--to=60]
#
# SIZE (640x360) is the size of the pictures and TILE (4x5) how many go on a
# strip. Needs xvfb-run and ffmpeg. OUT_FOLDER must be an absolute path.
set -euo pipefail
out="$1"
shift
root="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$out"
rm -f "$out"/still_*.jpg "$out"/strip_*.jpg
xvfb-run -a -s "-screen 0 1920x1080x24" timeout "${LIMIT:-500}" godot --path "$root" \
	--rendering-method gl_compatibility --resolution "${SIZE:-640x360}" \
	--write-movie "$out/film.avi" --fixed-fps 30 \
	res://tests/manual/drag_try_film.tscn -- "--stills=$out" "$@" > "$out/log.txt" 2>&1 || true
grep "^film:" "$out/log.txt" || true
grep -E "SCRIPT ERROR|^ERROR|^WARNING|Parse Error" "$out/log.txt" | sort | uniq -c || true
ffmpeg -v error -y -i "$out/film.avi" -vn "$out/film.wav" && rm -f "$out/film.avi"
ffmpeg -v error -y -pattern_type glob -i "$out/still_*.jpg" \
	-vf "scale=480:-1,tile=${TILE:-4x5}" -q:v 3 "$out/strip_%02d.jpg"
