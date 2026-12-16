#!/usr/bin/env bash
# Multi-process network check: a host, a client, and a late joiner that leaves
# early. Verifies roster and world seed on every peer, cleanup when a client
# disconnects, and cleanup when the host goes away.
#
# Usage: tests/manual/net_smoke.sh        (set GODOT to the Godot 4 binary)
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47778}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label, mode, lifetime
	"$GODOT" --headless --path "$ROOT" res://tests/manual/net_smoke.tscn -- \
		"--$2" "--label=$1" "--port=$PORT" "--lifetime=$3" >"$LOGS/$1.log" 2>&1 &
}

field() { # line, key
	sed -n "s/.*[ ]$2=\([^ ]*\).*/\1/p" <<<"$1"
}

last_event() { # label, event
	grep "event=$2 " "$LOGS/$1.log" | tail -1
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

# t=0 host up for 7s; t=1 client "early" joins and outlives the host;
# t=3 client "late" joins and leaves at t=5.
run_peer host host 7
sleep 1
run_peer early join 20
sleep 2
run_peer late join 2
wait

HOST_SEED="$(field "$(last_event host tick)" seed)"
check "host chose a world seed" "$([ "${HOST_SEED:-0}" != 0 ] && echo yes)" "yes"

check "host saw all three players" \
	"$(grep -c 'event=tick count=3 ' "$LOGS/host.log" | sed 's/[1-9][0-9]*/yes/')" "yes"
check "host is authoritative" "$(field "$(last_event host tick)" host)" "true"
check "client is not authoritative" "$(field "$(last_event early tick)" host)" "false"

check "late joiner sees existing players" "$(field "$(last_event late closing)" count)" "3"
check "late joiner received the world seed" "$(field "$(last_event late closing)" seed)" "$HOST_SEED"
check "early client received the world seed" "$(field "$(last_event early tick)" seed)" "$HOST_SEED"

check "host dropped the client that left" "$(field "$(last_event host closing)" count)" "2"
check "other client dropped the client that left" "$(field "$(last_event early tick)" count)" "2"

ENDED="$(last_event early session_ended:host_disconnected)"
check "client noticed the host leaving" "$([ -n "$ENDED" ] && echo yes)" "yes"
check "client roster cleared after host left" "$(field "$ENDED" count)" "0"
check "client seed cleared after host left" "$(field "$ENDED" seed)" "0"

check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
