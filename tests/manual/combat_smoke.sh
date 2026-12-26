#!/usr/bin/env bash
# Multi-process combat check: a client's honest hit claim damages the target
# on every peer, dishonest claims are refused by the host, and a late joiner
# sees the target's current health. The drones are heard rocking, dropping
# and starting up by the peers that were there, and a late joiner finds a
# dropped drone down without hearing it fall.
#
# Usage: tests/manual/combat_smoke.sh     (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every peer receiving everything through a poor connection:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/combat_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47781}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
# What a reliable message can take on that link beyond a clean one, ms: the
# worst delay plus three resends, each a further round trip. Every peer
# stays that much longer so what it is waiting for still gets through.
RELIABLE_SLACK=$(((LAG + JITTER) + 3 * (2 * LAG + JITTER)))
lifetime() { # seconds on a clean link
	awk "BEGIN { print $1 + $RELIABLE_SLACK / 1000 }"
}
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label, mode, lifetime, extra args...
	local label="$1" mode="$2" lifetime="$3"
	shift 3
	"$GODOT" --headless --path "$ROOT" res://tests/manual/combat_smoke.tscn -- \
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

count_event() { # label, event prefix
	grep -c "event=$2" "$LOGS/$1.log"
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

# t=0 host; t=1 "shooter" joins and sends its claims a second later;
# t=2.5 the host drops the third dummy, which stands up again at t=5;
# t=3.5 "late" joins after the damage is done. The clients leave a second apart
# (t=6 and t=7): two leaving in the same instant makes Godot's ENet relay log
# an error on the host, which would trip the last check. On a conditioned
# link every peer leaves RELIABLE_SLACK later, still a second apart.
run_peer host host "$(lifetime 9)" --drop-after=2.5
sleep 1
run_peer shooter join "$(lifetime 6)" --shoot
sleep 2.5
run_peer late join "$(lifetime 2)"
wait

# One rifle headshot: 20 damage x 2 = 40, leaving 60 of 100.
check "host applied the honest headshot" "$(field "$(last_event host closing)" health)" "60"
check "host recorded exactly one hit" "$(count_event host damage_dealt)" "1"
check "host saw the hit as someone else's" "$(count_event host 'damage_dealt:head:40:theirs')" "1"
check "shooter saw the confirmed hit as its own" "$(count_event shooter 'damage_dealt:head:40:mine')" "1"
check "shooter's copy of the target matches" "$(field "$(last_event shooter closing)" health)" "60"
check "late joiner received current health" "$(field "$(last_event late closing)" health)" "60"
check "late joiner did not replay the hit" "$(count_event late damage_dealt)" "0"
check "host's target felt the hit, from the shooter's side" "$(count_event host 'hit_taken:head:40:away')" "1"
check "shooter's copy of the target felt the same hit" "$(count_event shooter 'hit_taken:head:40:away')" "1"
check "late joiner's target felt nothing" "$(count_event late hit_taken)" "0"

check "host and shooter each heard the hit dummy rock, once" \
	"$(count_event host 'noise:drone_stagger') $(count_event shooter 'noise:drone_stagger')" "1 1"
check "host and shooter each heard the third dummy drop, once" \
	"$(count_event host 'noise:drone_down') $(count_event shooter 'noise:drone_down')" "1 1"
check "late joiner found it down" "$(field "$(last_event late caught_up)" downed)" "0"
check "late joiner did not hear it rock or fall" \
	"$(count_event late 'noise:drone_stagger') $(count_event late 'noise:drone_down')" "0 0"
check "every peer heard it start up again, once" \
	"$(count_event host 'noise:drone_up') $(count_event shooter 'noise:drone_up') $(count_event late 'noise:drone_up')" \
	"1 1 1"
check "and saw it standing at full health" \
	"$(field "$(last_event host closing)" downed) $(field "$(last_event shooter closing)" downed) $(field "$(last_event late closing)" downed)" \
	"100 100 100"

check "shot through a wall refused" "$(count_event host rejected:NO_LINE_OF_SIGHT)" "1"
check "dummy behind the wall untouched" "$(field "$(last_event host closing)" hidden)" "100"
check "shot from where the shooter is not refused" "$(count_event host rejected:ORIGIN_MISMATCH)" "1"
check "shot aimed away refused" "$(count_event host rejected:OFF_AIM)" "1"
check "unknown target refused" "$(count_event host rejected:UNKNOWN_TARGET)" "1"
check "unknown zone refused" "$(count_event host rejected:UNKNOWN_ZONE)" "1"
check "unknown weapon refused" "$(count_event host rejected:UNKNOWN_WEAPON)" "1"
check "round stamped in the future refused" "$(count_event host rejected:BAD_TIME)" "1"
check "shooter had the host's clock before it fired" \
	"$(field "$(last_event shooter sent_honest_claim)" clock)" "true"
check "clients never judge claims" "$(cat "$LOGS/shooter.log" "$LOGS/late.log" | grep -c 'event=rejected')" "0"

check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
