#!/usr/bin/env bash
# Multi-process check of Cold Acre's animals: a host at the ledge, a friend in
# the kitchen among them, and one who comes while they dig. The water house
# rings, one of them is killed, the host leaves, and the friend goes on alone
# with those that are left. The peers must agree on all of it.
#
# Usage: tests/manual/farm_film_smoke.sh      (set GODOT to the Godot 4 binary)
#   LAG=120 JITTER=40 LOSS=10 tests/manual/farm_film_smoke.sh   (a poor link)
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47836}"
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

run_peer() { # label, mode, start, until, extra args...
	local label="$1" mode="$2" start="$3" until="$4"
	shift 4
	"$GODOT" --headless --path "$ROOT" res://tests/manual/farm_film_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$PORT" "--start=$start" "--until=$until" \
		${LINK[@]+"${LINK[@]}"} "$@" >"$LOGS/$label.log" 2>&1 &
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

within() { # place, place, m: yes or no
	awk -v a="$1" -v b="$2" -v most="$3" 'BEGIN {
		split(a, p, ","); split(b, q, ",")
		print (a != "" && b != "" && sqrt((p[1]-q[1])^2 + (p[2]-q[2])^2) <= most) ? "yes" : "no"
	}'
}

when() { # the host's event: its time, or nothing
	grep "event=$1 " "$LOGS/host.log" 2>/dev/null | sed -n '1s/.* t=\([0-9.]*\).*/\1/p'
}

begun="$(date +%s)"
run_peer host host 0 170
sleep 1
run_peer friend join 1 200 --goes-on
while [ -z "$(when placed)" ] && [ $(($(date +%s) - begun)) -lt 100 ]; do sleep 0.5; done
sleep 9
run_peer late join $(($(date +%s) - begun)) 170
wait
PLACED="$(when placed)"; ALL_DIG="$(when all_dig)"; KILLED="$(when killed)"
[ -n "$KILLED" ] || { echo "FAIL  the host got to the end; logs: $LOGS"; exit 1; }
last="$(grep "event=tick " "$LOGS/friend.log" | tail -1)"

SPOT_7="-15.5,-12.5"; SPOT_8="-3,-12"; SPOT_9="-11.5,7.5"
for label in host friend; do
	line="$(at "$label" "$PLACED")"
	check "$label, before: three of them" "$(field "$line" count)" 3
	for number in 7 8 9; do
		spot="SPOT_$number"
		check "$label: $number is near its spot" "$(within "$(field "$line" "p$number")" "${!spot}" 4.5)" yes
	done
done
check "friend: stands in the kitchen, unhurt" \
	"$(within "$(field "$(at friend "$PLACED")" at)" "10,-6" 1.5) $(field "$(at friend "$PLACED")" hp)" "yes 100"
for label in host friend late; do
	line="$(at "$label" "$ALL_DIG")"
	for number in 7 8 9; do
		check "$label, after the ring: $number digs" "$(field "$line" "a$number")" "DIG.1"
		check "$label: $number is where the host has it" \
			"$(within "$(field "$line" "p$number")" "$(field "$(at host "$ALL_DIG")" "p$number")" 0.2)" yes
	done
	check "$label: hears them" "$([ "$(field "$line" strokes)" -gt 0 ] && echo yes)" yes
	check "$label: 9 is dead" "$(field "$(at "$label" "$KILLED")" a9)" "DEAD.0"
done
line="$last"
check "friend, alone: decides now" "$(field "$line" host)" true
check "friend: the two that live stand there as it comes again" \
	"$(field "$line" count) $(field "$line" a7 | cut -d. -f1) $(field "$line" a8 | cut -d. -f1)" "2 ROAM ROAM"
for label in host friend late; do
	check "$label: no script errors" "$(grep -c "SCRIPT ERROR" "$LOGS/$label.log")" 0
done

echo "logs: $LOGS"
if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed"
	exit 1
fi
echo "all checks passed"
