#!/usr/bin/env bash
# The three ways through Cold Acre's yard (farm_ways.gd, which says what they
# are) with a scripted player, over several seeds, one line each:
#
#   SEEDS="1 2 3" SKILLS="good clumsy" tests/manual/farm_ways.sh quiet water fight
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
for play in "$@"; do
	for skill in ${SKILLS:-good clumsy}; do
		for seed in ${SEEDS:-1 2 3}; do
			timeout "${LIMIT:-240}" "${GODOT:-godot}" --headless --path "$root" --fixed-fps 60 \
				res://tests/manual/farm_ways.tscn -- "--play=$play" "--skill=$skill" "--seed=$seed" 2>&1 \
				| tee "${LOG:-/dev/null}" | grep -E "^ways:|SCRIPT ERROR" || echo "ways: $play $skill seed $seed said nothing"
		done
	done
done
