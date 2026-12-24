#!/usr/bin/env bash
# The way round the story's valley on foot, some 3 km, by a scripted player
# in the real main scene, past plain boxes where its places will stand:
#
#   walk    alone, walking, the world six times as fast
#   sprint  alone, sprinting, likewise
#   guest   a guest sprints it in real time (10 minutes) while its host stays
#           in the yard; LAG, JITTER (ms) and LOSS (%) spoil the link
#
# Checked: comes home, is stuck nowhere, has solid ground under it on every
# tick, no step of it is refused by the host's judge; host and guest have the
# same ground. It says how long each leg took.
#
# Usage: tests/manual/valley_walk.sh [walk] [sprint] [guest]
# (walk and sprint by default; set GODOT to the Godot 4 binary)
#
# Pictures of the way, from every man to the next and from each place:
#   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
#     --rendering-method gl_compatibility res://tests/manual/valley_walk.tscn \
#     -- --pictures=/tmp/pictures
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47861}"
LINK="--lag=${LAG:-0} --jitter=${JITTER:-0} --loss=${LOSS:-0}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
LONGEST=900
FAILURES=0

run() { # name, arguments...
	local name="$1"
	shift
	timeout "$LONGEST" "$GODOT" --headless --path "$ROOT" res://tests/manual/valley_walk.tscn -- \
		"$@" >"$LOGS/$name.log" 2>&1
}

field() { # name, event, key: from the details of the last such event
	grep "event=$2 " "$LOGS/$1.log" | tail -n 1 | sed -n "s/.* $3=\([^=]*\) [a-z_]*\(=.*\)\{0,1\}$/\1/p"
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

check_round() { # name of who walked
	check "$1: comes home" "$(grep -c 'event=home ' "$LOGS/$1.log")" "1"
	check "$1: is stuck nowhere" "$(field "$1" round stuck_at)" "[]"
	check "$1: solid ground under it on every tick" "$(field "$1" round gaps)" "0"
	check "$1: no errors logged" "$(grep -c 'ERROR' "$LOGS/$1.log")" "0"
	grep 'event=leg ' "$LOGS/$1.log" | sed 's/.* name=/      /; s/ end$//'
}

[ $# -eq 0 ] && set -- walk sprint
for name in "$@"; do
	echo "--- $name"
	case "$name" in
	walk | sprint)
		run "$name" --haste=6 "--$name"
		check_round "$name"
		check "$name: the judge refuses nothing" "$(field "$name" home refused | tr -d ' ')" "{}"
		;;
	guest)
		# shellcheck disable=SC2086
		run host --part=host "--port=$PORT" $LINK &
		sleep 8
		# shellcheck disable=SC2086
		run guest --part=guest "--port=$PORT" --sprint $LINK
		wait
		check_round guest
		check "guest: on the ground of its host" \
			"$(field guest begins ground)" "$(field host begins ground)"
		check "host: refuses nothing" "$(field host guest_left refused | tr -d ' ')" "{}"
		check "host: sends nobody back" "$(field host guest_left sent_back)" "0"
		check "host: has solid ground under its guest on every tick" "$(field host guest_left gaps)" "0"
		;;
	*)
		echo "there is no round '$name'"
		exit 2
		;;
	esac
done

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
