#!/usr/bin/env bash
# One scripted player among Cold Acre's blind fetchers (farm_film_acre.gd,
# which says what it can play). Prints what happened, as fast as it runs:
#
#   tests/manual/farm_film_acre.sh PLAY [--seed=1] ...
#
# and with OUT set to a folder (an absolute path) films it there, a picture
# every 0.5 s, joined into sheets to look through:
#
#   OUT=/tmp/film tests/manual/farm_film_acre.sh careful --eye=yard --every=1
#
# Films need xvfb-run and ffmpeg. TILE is how a sheet is laid out.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
scene="res://tests/manual/farm_film_acre.tscn"
play="${1:-careful}"
shift || true
if [ -z "${OUT:-}" ]; then
	exec "${GODOT:-godot}" --headless --path "$root" --fixed-fps 60 "$scene" -- "--play=$play" "$@"
fi
mkdir -p "$OUT"
xvfb-run -a -s "-screen 0 960x540x24" timeout "${LIMIT:-900}" "${GODOT:-godot}" --path "$root" \
	--rendering-method "${RENDERER:-gl_compatibility}" --resolution "${SIZE:-640x360}" --fixed-fps 60 \
	"$scene" -- "--play=$play" "--stills=$OUT" "$@" 2>&1 | tee "$OUT/log.txt" | grep -E "^acre:|ERROR" || true
ffmpeg -v error -y -pattern_type glob -i "$OUT/still_*.jpg" -vf "tile=${TILE:-4x4}" -q:v 4 "$OUT/sheet_%02d.jpg"
