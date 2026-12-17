#!/usr/bin/env bash
# Multi-process shot check: every round a client fires is also flown on the
# host and on the other client, the host's rounds are flown on both clients,
# and a late joiner flies only the rounds fired after it joined. Each of
# those rounds is heard once on every peer that flew it, as the shooter's
# own or as another player's, and every round that strikes is heard to.
#
# Usage: tests/manual/shots_smoke.sh      (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) to run the same checks with every peer
# receiving the others' shots late and unevenly. Shots are sent unreliably,
# so the counts checked here cannot hold with loss; that is not offered.
#   LAG=120 JITTER=40 tests/manual/shots_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47795}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter"
fi
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label, mode, lifetime, extra args...
	local label="$1" mode="$2" lifetime="$3"
	shift 3
	"$GODOT" --headless --path "$ROOT" res://tests/manual/sync_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$PORT" "--lifetime=$lifetime" \
		${LINK[@]+"${LINK[@]}"} "$@" \
		>"$LOGS/$label.log" 2>&1 &
}

field() { # line, key
	sed -n "s/.*[ ]$2=\([^ ]*\).*/\1/p" <<<"$1"
}

event_line() { # label, event, which (1 = first)
	grep "event=$2 " "$LOGS/$1.log" | sed -n "$3p"
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

check_true() { # description, awk condition
	check "$1" "$(awk "BEGIN { print ($2) ? \"yes\" : \"no\" }")" "yes"
}

# t=0    host; fires a burst at about t=4.5.
# t=1    "shooter" joins; fires bursts at about t=2.2 and t=5.2.
# t=3.5  "late" joins, after the shooter's first burst.
# late leaves at t=7, shooter at t=8.5, host at t=10.
run_peer host host 10 --fire-after=4.5
sleep 1
run_peer shooter join 7.5 --fire-after=1,4
sleep 2.5
run_peer late join 3.5
wait

FIRST="$(field "$(event_line shooter burst_done 1)" shots)"
HOST_SHOTS="$(field "$(event_line host burst_done 1)" shots)"
SHOOTER_END="$(field "$(event_line shooter closing 1)" shots)"
HOST_END="$(field "$(event_line host closing 1)" shots)"
LATE_END="$(field "$(event_line late closing 1)" shots)"
# The host's own burst comes after the shooter's first, which it also drew.
HOST_OWN=$((HOST_SHOTS - FIRST))
SHOOTER_OWN=$((SHOOTER_END - HOST_OWN))
SECOND=$((SHOOTER_OWN - FIRST))

check_true "shooter fired a first burst" "$FIRST >= 3"
check_true "shooter fired a second burst" "$SECOND >= 3"
check_true "host fired a burst of its own" "$HOST_OWN >= 3"
check "host flew every round: its own and both of the shooter's bursts" \
	"$HOST_END" "$((HOST_OWN + SHOOTER_OWN))"
check "shooter flew every round: its own and the host's" \
	"$SHOOTER_END" "$((SHOOTER_OWN + HOST_OWN))"
check "late joiner flew only the rounds fired after it joined" \
	"$LATE_END" "$((HOST_OWN + SECOND))"
check "late joiner had flown nothing when it joined" \
	"$(field "$(event_line late session_started 1)" shots)" "0"
check "host and shooter agree on how many rounds struck something" \
	"$(field "$(event_line host closing 1)" impacts)" \
	"$(field "$(event_line shooter closing 1)" impacts)"
check "host heard each of the shooter's rounds once, and its own as its own" \
	"$(field "$(event_line host closing 1)" fire_theirs) $(field "$(event_line host closing 1)" fire_mine)" \
	"$SHOOTER_OWN $HOST_OWN"
check "shooter heard its own rounds as its own, and each of the host's" \
	"$(field "$(event_line shooter closing 1)" fire_mine) $(field "$(event_line shooter closing 1)" fire_theirs)" \
	"$SHOOTER_OWN $HOST_OWN"
check "late joiner heard only the rounds fired after it joined" \
	"$(field "$(event_line late closing 1)" fire_theirs) $(field "$(event_line late closing 1)" fire_mine)" \
	"$((HOST_OWN + SECOND)) 0"
check "host heard every round that struck something strike" \
	"$(field "$(event_line host closing 1)" struck)" "$(field "$(event_line host closing 1)" impacts)"
check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
