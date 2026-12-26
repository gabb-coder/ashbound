#!/usr/bin/env bash
# Multi-process check of holding E and carrying, with a stand-in for the
# story's yard (tests/support/hold_yard.gd). A guest takes a lid, carries it,
# puts it down, takes it up again and sets it on a vent; the host helps it
# pack the rim; a third player joins while the lid is on its way, takes
# another and leaves with it in its hands.
#
# Usage: tests/manual/story_hold_smoke.sh      (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with a stand-in for a poor connection between the peers:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/story_hold_smoke.sh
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

run_peer() { # role, start, until
	"$GODOT" --headless --path "$ROOT" res://tests/manual/story_hold_smoke.tscn -- \
		"--role=$1" "--port=$PORT" "--start=$2" "--until=$3" \
		${LINK[@]+"${LINK[@]}"} >"$LOGS/$1.log" 2>&1 &
}

lines() { # label, event
	grep "event=$2 " "$LOGS/$1.log"
}

at() { # label, seconds: its first tick from then on
	lines "$1" tick | awk -v from="$2" 'match($0, / t=[0-9.]+/) {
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

# Whether a number lies in a range, for check.
within() { # value, least, most
	awk -v v="$1" -v a="$2" -v b="$3" 'BEGIN { print (v != "" && v >= a && v <= b) ? "yes" : "no: " v }'
}

when() { # label, event: when it was first logged
	field "$(lines "$1" "$2" | head -n 1)" t
}

count() { # label, event
	lines "$1" "$2" | wc -l | tr -d ' '
}

# What each peer does and when stands in _plan_* of story_hold_smoke.gd. Each
# takes four seconds to load before it hosts or joins, and six on a busy
# machine, so the first two start before t=0.
run_peer host -3 35
sleep 1
run_peer guest -2 34
sleep 12.5
run_peer late 10.5 28
wait

check "guest: is offered the lid it walks up to" "$(field "$(at guest 7.9)" target)" "take.lid.a"
check "guest: rifle down as soon as E is down" "$(field "$(at guest 8.15)" free)" "false"
for label in host guest; do
	check "$label: the lid is in the guest's hands, and drawn there" \
		"$(field "$(at "$label" 9.4)" carries) $(field "$(at "$label" 9.4)" drawn)" "lid.a:carried 1"
done
check "host: the guest's rifle is slung" "$(field "$(at host 9.4)" slung)" "1"
check "guest: walks at a carrier's speed, sprint held or not" \
	"$(within "$(field "$(at guest 10.6)" speed)" 2.9 3.1)" "yes"
check "guest: a tap puts it down" \
	"$(field "$(at guest 14.4)" mine) $(field "$(at guest 14.4)" free) $(field "$(at guest 14.4)" drawn)" "none true 0"
check "both have it lying in the same place" \
	"$(field "$(at guest 14.4)" carries)" "$(field "$(at host 14.4)" carries)"
check "it lies" "$(field "$(at host 14.4)" carries | grep -c 'lid.a:lies@')" "1"
check "guest: takes it up again" "$(field "$(at guest 16.4)" mine)" "lid.a"
check "late: joins with the lid on its way, and sees it carried" \
	"$(field "$(at late 17.5)" carries) $(field "$(at late 17.5)" drawn) $(field "$(at late 17.5)" slung)" "lid.a:carried 1 1"
for label in host guest late; do
	check "$label: the lid is set" "$(field "$(at "$label" 22.2)" vent)" "set/0.00"
done
check "nobody is told twice" \
	"$(count host finished:set.vent.two:1) $(count guest finished:set.vent.two:1) $(count late finished:set.vent.two:1)" "1 1 1"
check "late: carries a lid too" "$(field "$(at late 21.5)" mine)" "lid.c"
check "host: sees it" "$(field "$(at host 22.3)" drawn)" "1"

# Alone from 22.5, two from 24: the 6 s of work take 1.5 + 2.25.
TOGETHER="$(when host hold:pack.vent.two:2)"
DONE="$(when host finished:pack.vent.two:2)"
ALONE="$(when host hold:pack.vent.two:1)"
check "two pack it together, sooner than one could" \
	"$(within "$(awk -v a="$ALONE" -v b="$DONE" 'BEGIN { print b - a }')" 3.4 4.4)" "yes"
check "what is left goes twice as fast" \
	"$(awk -v a="$ALONE" -v b="$TOGETHER" -v c="$DONE" \
		'BEGIN { d = (b - a) + 2 * (c - b) - 6; print (d > -0.3 && d < 0.3) ? "yes" : "no: " d }')" "yes"
for label in host guest; do
	check "$label: it is packed" "$(field "$(at "$label" 27.8)" vent)" "lidded/1.00"
done

# The late one leaves at 25.5, some 6 m from where it took its lid.
GONE="$(field "$(at host 27)" carries | tr ';' '\n' | grep lid.c)"
check "host: the lid of the one who left lies there" "$(grep -c 'lid.c:lies@' <<<"$GONE")" "1"
WHERE="${GONE#*@}"
LEFT_AT="$(field "$(lines late tick | awk 'match($0, / t=[0-9.]+/) && substr($0, RSTART + 3, RLENGTH - 3) + 0 < 25.4' | tail -n 1)" at)"
check "where they stood" \
	"$(awk -F, -v at="$LEFT_AT" '{ split(at, p, ","); dx = $1 - p[1]; dz = $2 - p[3]; print (dx * dx + dz * dz < 1) ? "yes" : "no" }' <<<"$WHERE")" "yes"
check "guest: has it there too" "$(field "$(at guest 27)" carries | tr ';' '\n' | grep lid.c)" "$GONE"
check "nobody is drawn with a lid any more" \
	"$(field "$(at host 28)" drawn) $(field "$(at guest 28)" drawn)" "0 0"

check "guest: had fired" "$(within "$(field "$(at guest 30)" ammo)" 1 29)" "yes"
check "guest: fills up" "$(field "$(at guest 32.8)" ammo)" "30"
for label in host guest; do
	check "$label: hears the ammunition taken while it is taken" \
		"$(awk -v a="$(when "$label" magazine)" -v b="$(when "$label" finished:ammo:1)" \
			'BEGIN { print (a != "" && a < b - 0.3) ? "yes" : "no: " a " " b }')" "yes"
done
check "the host believed every step" "$(field "$(at host 33)" refused)" "0"
check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
