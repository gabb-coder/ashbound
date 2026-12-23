#!/usr/bin/env bash
# Multi-process lobby check: four copies of the real main scene work the
# lobby menu. One hosts, one joins, plays and leaves, one joins late and is
# still there when the host leaves, and one tries to join where nobody is
# hosting.
#
# Usage: tests/manual/lobby_smoke.sh      (set GODOT to the Godot 4 binary)
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47792}"
EMPTY_PORT="${EMPTY_PORT:-47793}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label, mode, port, lifetime, extra args...
	local label="$1" mode="$2" port="$3" lifetime="$4"
	shift 4
	"$GODOT" --headless --path "$ROOT" res://tests/manual/lobby_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$port" "--lifetime=$lifetime" "$@" \
		>"$LOGS/$label.log" 2>&1 &
}

lines() { # label, event
	grep "event=$2 " "$LOGS/$1.log"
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

has() { # description, text to search, fixed string that must be in it
	check "$1" "$(grep -c -F -- "$3" <<<"$2" | sed 's/[1-9][0-9]*/found/')" "found"
}

# t=0  "lonely" tries a port nobody hosts on; gives up after the connect timeout.
# t=0  host presses Host; presses Leave at t=9.
# t=1  "guest" joins, closes the menu at t=2, walks, presses Leave at t=5.
# t=3  "late" joins, closes the menu at t=4, is still in when the host leaves.
run_peer lonely join "$EMPTY_PORT" 11
run_peer host host "$PORT" 11 --leave-after=9
sleep 1
run_peer guest join "$PORT" 7 --close-after=1 --leave-after=4
sleep 2
run_peer late join "$PORT" 9 --close-after=1
wait

has "host: Host button starts hosting" \
	"$(lines host pressed)" "status=[Hosting on port $PORT  -  1 / 4 players]"
has "host: status counted up to three players" \
	"$(lines host tick)" "players=3 z=0.00 status=[Hosting on port $PORT  -  3 / 4 players]"
has "host: status dropped to two when the guest left" \
	"$(lines host tick | grep -A99 '3 / 4' | tail -n +2)" "players=2 z=0.00 status=[Hosting on port $PORT  -  2 / 4 players]"
has "host: Leave button returns to solo" \
	"$(lines host left)" "status=[Playing solo] message=[]"
has "host: never moved, menu open the whole time" \
	"$(lines host tick | tail -1)" "open=true players=1 z=0.00"

has "guest: Join button starts connecting" \
	"$(lines guest pressed)" "status=[Connecting to 127.0.0.1:$PORT ...]"
has "guest: status shows the session with three players" \
	"$(lines guest tick)" "players=3 "
has "guest: makes the host's ground, not its own" "$(lines guest tick)" "ground=77 "
has "guest: connected status names the host" \
	"$(lines guest tick)" "status=[Connected to 127.0.0.1:$PORT  -  3 / 4 players]"
check "guest: stood still while the menu was open" \
	"$(sed '/open=false/,$d' "$LOGS/guest.log" | grep 'SMOKE ' | grep -v -c ' z=0.00 ')" "0"
GUEST_LEFT="$(lines guest left)"
check "guest: walked once the menu was closed" \
	"$(awk "BEGIN { print ($(field "$GUEST_LEFT" z) < -3) ? \"yes\" : \"no\" }")" "yes"
has "guest: Leave button returns to solo with the menu open" \
	"$GUEST_LEFT" "open=true"
has "guest: is a solo player again" \
	"$(lines guest tick | tail -1)" "open=true players=1 "
has "guest: solo status after leaving" \
	"$(lines guest tick | tail -1)" "status=[Playing solo] message=[]"
check "guest: stands still again with the menu open" \
	"$(field "$(lines guest tick | tail -2 | head -1)" z)" "$(field "$(lines guest tick | tail -1)" z)"

has "late: joined a session already under way" \
	"$(lines late tick)" "players=3 "
has "late: had closed the menu" "$(lines late tick)" "open=false"
has "late: told that the host ended the session" \
	"$(lines late ended:host_disconnected)" "message=[The host ended the session.]"
has "late: menu came back up and it is solo again" \
	"$(lines late tick | tail -1)" "open=true players=1 "

has "lonely: told that the connection failed" \
	"$(lines lonely ended:connection_failed)" "status=[Playing solo] message=[Could not connect to 127.0.0.1:$EMPTY_PORT.]"
has "lonely: can try again" "$(lines lonely tick | tail -1)" "open=true players=1 "

check "every button press was possible" "$(cat "$LOGS"/*.log | grep -c 'cannot_press')" "0"
check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
