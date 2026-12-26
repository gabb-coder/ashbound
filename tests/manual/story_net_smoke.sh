#!/usr/bin/env bash
# Multi-process story check: a host starts the story and hosts, one friend
# joins, another joins later. The host moves the story on, loses a change on
# the way, and leaves; whoever is left goes on alone. Then two more: a host
# whose story is another version, and someone who tries to join it.
#
# Usage: tests/manual/story_net_smoke.sh      (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with a stand-in for a poor connection between the peers:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/story_net_smoke.sh
#
# It goes by the clock, and gives each peer some four seconds to load. PACE
# (whole) makes each of these seconds last so many: 3 by default, for the
# level of both chapters can take seven seconds. More on a busy machine:
#   PACE=5 tests/manual/story_net_smoke.sh
set -u

PACE="${PACE:-3}"
GODOT="${GODOT:-godot}"
PORT="${PORT:-47824}"
OTHER_PORT="${OTHER_PORT:-47825}"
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

run_peer() { # label, mode, port, start, until, extra args...
	local label="$1" mode="$2" port="$3" start="$4" until="$5"
	shift 5
	"$GODOT" --headless --path "$ROOT" res://tests/manual/story_net_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$port" "--start=$start" "--until=$until" "--pace=$PACE" \
		${LINK[@]+"${LINK[@]}"} "$@" >"$LOGS/$label.log" 2>&1 &
}

lines() { # label, event
	grep "event=$2 " "$LOGS/$1.log"
}

at() { # label, seconds: its first tick from then on
	lines "$1" tick | awk -v from="$2" 'match($0, / t=[0-9.]+/) {
		if (substr($0, RSTART + 3, RLENGTH - 3) + 0 >= from) { print; exit }
	}'
}

once_in() { # label, seconds: its first tick from then on in which it has the story
	lines "$1" tick | grep " story=true " | awk -v from="$2" 'match($0, / t=[0-9.]+/) {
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

same() { # description, line, line, keys...
	local what="$1" one="$2" other="$3" key
	shift 3
	for key in "$@"; do
		check "$what: $key" "$(field "$one" "$key")" "$(field "$other" "$key")"
	done
}

# t=0    host starts the story, then hosts; leaves at 20.
# t=1    guest joins; asks to hold a vent at 16.4; is left alone at 20 and
#        moves the story on by itself at 24.
# t=7    host: a step, a lid set, a lid given to guest, a hold, a line.
# t=9    host: a change nobody is told of, and at 9.5 one they are.
# t=10   late joins; is given a lid and a place in a hold at 14.5; leaves at
#        17.2.
# t=17.8 host picks up a lid itself.
# Each peer takes some four seconds to load before it hosts or joins.
run_peer host host "$PORT" 0 22 --leave-at=20
run_peer oldhost host "$OTHER_PORT" 0 12 --other-version
sleep "$PACE"
run_peer guest join "$PORT" 1 27 --ask-hold-at=16.4 --go-on-at=24
run_peer stranger join "$OTHER_PORT" 1 12
sleep $((9 * PACE))
run_peer late join "$PORT" 10 22 --leave-at=17.2
wait

HOST="$(at host 13.3)"
# With a poor connection it is in later in some runs; nothing changes until 14.5.
JOINED="$(once_in late 13.3)"
check "host: started the story once, offline" \
	"$(grep -c 'event=story_loaded ' "$LOGS/host.log") $(grep -c -E 'started_online|cannot_' "$LOGS/host.log")" "1 0"
check "host: starts south of the arch" "$(field "$(at host 6.2)" at)" "-10,100"
check "guest: starts beside it, at the walk in" "$(field "$(at guest 6.2)" at)" "-8,100"
check "guest: is in the story, and does not decide it" \
	"$(field "$(at guest 6.2)" story) $(field "$(at guest 6.2)" host)" "true false"
check "guest: has the story's things in its yard" "$(field "$(at guest 6.2)" level)" "true"
same "guest hears of every change" "$(at guest 8.3)" "$(at host 8.3)" step revision values holds carries lines
check "guest: carries, holds with the host" \
	"$(field "$(at guest 8.3)" carries) $(field "$(at guest 8.3)" holds)" "lid_one:carried vent.two:2"
check "host: something was lost on the way" "$(field "$HOST" revision)" "3"
same "guest gets over the lost change" "$(at guest 13.3)" "$HOST" revision values holds carries lines
same "late joiner is told everything" "$JOINED" "$HOST" step revision values holds carries lines
check "late: starts at the respawn point, past the walk in" "$(field "$JOINED" at)" "4,0"
check "late: hears the last line, for the screen to place" "$(lines late line:rim_station | wc -l | tr -d ' ')" "1"

for label in guest late; do
	same "$label, everything under way" "$(at "$label" 15.8)" "$(at host 15.8)" \
		revision values moments holds carries lines
done
check "host: is asked for a hold, once by the guest" \
	"$(lines host hold_requested:vent.six:true | wc -l | tr -d ' ')" "1"
check "late: its lid lies where it stood, its place in the hold is free" \
	"$(field "$(at host 18.2)" carries | grep -c 'lid_three:lies@4,0') $(field "$(at host 18.2)" holds)" \
	"1 vent.two:2,vent.five:1"
same "guest hears of both" "$(at guest 19.2)" "$(at host 19.2)" holds carries

LATE="$(at late 19.5)"
check "late: goes on alone with its own copy" \
	"$(field "$LATE" story) $(field "$LATE" host) $(field "$LATE" step) $(field "$LATE" card)" "true true lid_two false"

check "host: goes on alone too, holding and carrying nothing" \
	"$(field "$(at host 20.6)" carries | grep -c carried) $(field "$(at host 20.6)" holds) $(grep -c 'event=story_loaded ' "$LOGS/host.log")" \
	"0 none 1"

ALONE="$(at guest 23)"
# The card goes by itself after some seconds, which PACE does not stretch.
LOADED="$(grep 'event=story_loaded ' "$LOGS/guest.log" | tail -1)"
check "guest: told that the host left, and loads its own copy once" \
	"$(lines guest ended:host_disconnected | wc -l | tr -d ' ') $(grep -c 'event=story_loaded ' "$LOGS/guest.log")" "1 1"
check "guest: decides the story now, with the card to show" \
	"$(field "$ALONE" story) $(field "$ALONE" host) $(field "$LOADED" card) $(field "$ALONE" level)" "true true true true"
check "guest: same step, no moments, nothing held or carried" \
	"$(field "$ALONE" step) $(field "$ALONE" moments) $(field "$ALONE" holds) $(field "$ALONE" carries)" "lid_two 0 none none"
check "guest: still knows what was said" "$(field "$ALONE" lines)" "rim_station,walk_softly"
check "guest: the unfinished lid is off, its packing kept" "$(field "$ALONE" five)" "open/0.5"
check "guest: starts again at the respawn point" "$(field "$ALONE" at)" "0,0"
check "guest: moves the story on by itself" "$(field "$(at guest 24.5)" step)" "lid_six"

check "stranger: turned away from another version's story, back in free roam" \
	"$(lines stranger ended:other_version | wc -l | tr -d ' ') $(field "$(at stranger 10)" story) $(field "$(at stranger 10)" level) $(field "$(at stranger 10)" step)." "1 false false ."

check "nobody fell, no step was refused" "$(cat "$LOGS"/*.log | grep -c -E 'event=(downed|refused) ')" "0"
check "no errors or warnings logged" \
	"$(cat "$LOGS"/*.log | grep -v "The host's story is another version" | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
