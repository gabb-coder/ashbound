#!/usr/bin/env bash
# Multi-process movement check: every peer gets one player per peer, a
# joining client starts at its own spawn slot, its movement and its crouch
# show up on the host and on a late joiner, players are removed when their
# peer leaves, and leaving a session does not move your own player. Its
# footfalls and its kit shifting as it crouches are heard on the host, and a
# late joiner hears none of what happened before it joined.
#
# Usage: tests/manual/sync_smoke.sh       (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every peer receiving the others' movement through a poor connection:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/sync_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47783}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
# The crouched stance, as PlayerStance.Kind numbers it, and standing.
CROUCH=1
STAND=0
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

check_true() { # description, awk condition
	check "$1" "$(awk "BEGIN { print ($2) ? \"yes\" : \"no\" }")" "yes"
}

# t=0 host. t=1 "walker" starts solo, walks, joins at t=2.5 and walks again.
# It crouches from t=5.5 to t=8. t=5.5 "late" joins. late leaves at t=7.5,
# walker at t=9.25, host at t=11.
# The gaps are wider than the 0.5 s log interval so no stage goes unlogged,
# and the walker leaves between two of the host's log lines, a full second
# after standing up, so a slow link still has time to show it standing.
run_peer host host 11
sleep 1
run_peer walker join 8.25 --walk --join-delay=1.5 --crouch-after=3 --crouch-for=2.5
sleep 4.5
run_peer late join 2
wait

WALKER_ID="$(field "$(last_event walker closing)" id)"
SOLO_Z="$(field "$(last_event walker joining)" z1)"
JOINED="$(grep 'event=tick ' "$LOGS/walker.log" | grep "id=$WALKER_ID" | head -1)"
LATE_CLOSING="$(last_event late closing)"
LATE_ID="$(field "$LATE_CLOSING" id)"
FINAL_Z="$(field "$(last_event walker closing)" "z$WALKER_ID")"

check_true "walker moved while solo" "$SOLO_Z < -3"
check "joining put the walker on the second spawn slot" \
	"$(field "$JOINED" "x$WALKER_ID") $(field "$JOINED" "z$WALKER_ID")" "2.00 0.00"
check "late joiner started on the third spawn slot" \
	"$(field "$LATE_CLOSING" "x$LATE_ID") $(field "$LATE_CLOSING" "z$LATE_ID")" "4.00 0.00"
check_true "walker moved again while in the session" "$FINAL_Z < -3"
check "host sees the walker's final position" \
	"$(field "$(grep "z$WALKER_ID=" "$LOGS/host.log" | tail -1)" "z$WALKER_ID")" "$FINAL_Z"
check "late joiner sees the walker's final position" \
	"$(field "$LATE_CLOSING" "z$WALKER_ID")" "$FINAL_Z"
check "host sees the late joiner on its slot" \
	"$(field "$(grep "x$LATE_ID=" "$LOGS/host.log" | tail -1)" "x$LATE_ID")" "4.00"

HOST_SAW_CROUCH="$(grep "s$WALKER_ID=$CROUCH " "$LOGS/host.log" | tail -1)"
check "walker crouched on its own screen" \
	"$(grep -c "s$WALKER_ID=$CROUCH e$WALKER_ID=0.98" "$LOGS/walker.log" | sed 's/[1-9][0-9]*/yes/')" "yes"
check "host sees the walker crouch, down to crouched eye height" \
	"$(field "$HOST_SAW_CROUCH" "e$WALKER_ID")" "0.98"
check "late joiner sees the walker already crouched" \
	"$(field "$LATE_CLOSING" "s$WALKER_ID") $(field "$LATE_CLOSING" "e$WALKER_ID")" "$CROUCH 0.98"
check "host sees the walker stand up again" \
	"$(field "$(grep "s$WALKER_ID=" "$LOGS/host.log" | tail -1)" "s$WALKER_ID") $(field "$(grep "e$WALKER_ID=" "$LOGS/host.log" | tail -1)" "e$WALKER_ID")" \
	"$STAND 1.62"
check "walker sees the host standing" \
	"$(field "$(last_event walker closing)" "s1") $(field "$(last_event walker closing)" "e1")" "$STAND 1.62"

SOLO_STEPS="$(field "$(last_event walker joining)" steps_mine)"
SESSION_STEPS=$(($(field "$(last_event walker closing)" steps_mine) - SOLO_STEPS))
HOST_HEARD="$(field "$(last_event host closing)" steps_theirs)"
check_true "walker heard its own footfalls, solo and in the session" \
	"$SOLO_STEPS >= 2 && $SESSION_STEPS >= 2"
# The host counts strides from where the walker joined, so it can be one out.
check_true "host heard the walker's footfalls, and none that were not taken" \
	"$HOST_HEARD >= 2 && $HOST_HEARD <= $SESSION_STEPS + 1"
check "host heard the walker's kit shift as it crouched and as it stood" \
	"$(field "$(last_event host closing)" gear_theirs)" "2"
check "nobody standing still was heard walking" \
	"$(field "$(last_event host closing)" steps_mine) $(field "$(last_event walker closing)" steps_theirs)" "0 0"
check "late joiner heard none of the steps taken before it joined" \
	"$(field "$LATE_CLOSING" steps_theirs) $(field "$LATE_CLOSING" steps_mine)" "0 0"

check "host had three players at the peak" \
	"$(grep -o 'count=[0-9]*' "$LOGS/host.log" | sort -u | tail -1)" "count=3"
check "late joiner has three players" "$(field "$LATE_CLOSING" count)" "3"
check "walker has three players while late is present" \
	"$(grep -c 'count=3 ' "$LOGS/walker.log" | sed 's/[1-9][0-9]*/yes/')" "yes"
check "host dropped late's player when it left" \
	"$(grep 'event=tick ' "$LOGS/host.log" | grep -A1 'count=3 ' | tail -1 | grep -o 'count=[0-9]*')" "count=2"
check "host is alone after both clients left" "$(field "$(last_event host closing)" count)" "1"

SOLO_AGAIN="$(last_event walker solo_again)"
check "walker is a solo player again after leaving" \
	"$(field "$SOLO_AGAIN" id) $(field "$SOLO_AGAIN" count)" "1 1"
check "leaving kept the walker where it stood" "$(field "$SOLO_AGAIN" z1)" "$FINAL_Z"

check "every peer always controls exactly one player" \
	"$(cat "$LOGS"/*.log | grep 'SMOKE ' | grep -v -c 'locals=1 ')" "0"
check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
