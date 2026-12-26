#!/usr/bin/env bash
# Multi-process check of the story's yard: a host, a friend who is there from
# the start and one who comes at the end. The host lids Vent Two, sets a lid
# on Vent Five, gives the friend the third and has Peg fall for good.
# Everyone must end up with the same yard, and the late one hear none of it.
#
# Usage: tests/manual/story_yard_smoke.sh      (set GODOT to the Godot 4 binary)
#   LAG=120 JITTER=40 LOSS=10 tests/manual/story_yard_smoke.sh   (a poor link)
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47826}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label, mode, start, until
	"$GODOT" --headless --path "$ROOT" res://tests/manual/story_yard_smoke.tscn -- \
		"--$2" "--label=$1" "--port=$PORT" "--start=$3" "--until=$4" \
		${LINK[@]+"${LINK[@]}"} >"$LOGS/$1.log" 2>&1 &
}

at() { # label, seconds: its first tick from then on
	grep "event=tick " "$LOGS/$1.log" | awk -v from="$2" 'match($0, / t=[0-9.]+/) {
		if (substr($0, RSTART + 3, RLENGTH - 3) + 0 >= from) { print; exit }
	}'
}

field() { # line, key
	sed -n "s/.*[ ]$2=\([^ ]*\).*/\1/p" <<<"$1"
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

# t=-3 host; t=-2 friend; t=7 lid on Two; t=9 Two sealed; t=14.5 lid on Five,
# third lid to the friend, Peg starts to fall; t=22 the late one. A peer takes
# four seconds to load, and six on a busy machine.
run_peer host host -3 32
sleep 1
run_peer friend join -2 31
sleep 24
run_peer late join 22 31
wait

for label in host friend; do
	line="$(at "$label" 6)"
	check "$label, before: Two burns" "$(field "$line" light)/$(field "$line" heat)" "0.80/1.90"
	line="$(at "$label" 13.5)"
	check "$label, sealed: Two is out" "$(field "$line" light)/$(field "$line" heat)" "0.00/0.00"
	check "$label: heard the lid drop and open" "$(field "$line" clang)" 3
	check "$label: heard Two choke" "$(field "$line" choke)" 1
	line="$(at "$label" 29)"
	check "$label: heard the second lid too" "$(field "$line" clang)" 6
	check "$label: heard Peg fall three times" "$(field "$line" falls)" 3
	check "$label: heard the stone" "$(field "$line" stone)" 1
done
line="$(at late 29.5)"
check "late: heard nothing of it" \
	"$(field "$line" clang)$(field "$line" choke)$(field "$line" falls)$(field "$line" stone)" 0000
# The late one learns it all a moment after its level is built, which on a busy
# machine is not long before 29 s.
for label in host friend late; do
	line="$(at "$label" 30)"
	check "$label, at the end: Two is out" "$(field "$line" light)/$(field "$line" heat)" "0.00/0.00"
	check "$label: the lids" "$(field "$line" lids)" "-7,-20;1,11;carried"
	check "$label: Peg lies" "$(field "$line" peg)/$(field "$line" head)" "false/$(field "$(at host 29)" head)"
	check "$label: the hum is a semitone down" "$(field "$line" hum)" "-1"
	check "$label: no script errors" "$(grep -c "SCRIPT ERROR" "$LOGS/$label.log")" 0
done

echo "logs: $LOGS"
if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed"
	exit 1
fi
echo "all checks passed"
