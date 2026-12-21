#!/usr/bin/env bash
# Multi-process lag compensation check: the host judges hit claims against a
# moving target (a RailMover) where the shooter saw it, not where it is when
# the claim arrives. The host's own rounds and a client's honest rounds,
# aimed where the client draws the rail (a moment in the past), are
# accepted. Claims aimed a metre above the drawn head, and claims stamped
# too long ago to rewind that far, are refused. A late joiner's honest
# rounds are accepted too, and the host forgets a client that leaves.
#
# Usage: tests/manual/lagcomp_smoke.sh    (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every peer receiving everything through a poor connection:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/lagcomp_smoke.sh
# Up to 120 ms, 40 ms and 10 % honest claims must still be accepted (95 %,
# and 90 % of the late joiner's ten), and from 100 ms judging them where the
# rail is when they arrive must refuse at least half. Beyond that profile a
# client's view delay reaches its cap; only "no dishonest claim accepted" and
# "no errors or warnings" are checked, and acceptance is reported:
#   LAG=250 JITTER=80 LOSS=5 tests/manual/lagcomp_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47797}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
# The worst link the honest checks are held to, and the delay from which
# the rail has moved too far for judging where it is now to pass.
BUDGET_LAG=120
BUDGET_JITTER=40
BUDGET_LOSS=10
COUNTERFACTUAL_FROM_LAG=100
WITHIN_BUDGET=yes
if [ "$LAG" -gt "$BUDGET_LAG" ] || [ "$JITTER" -gt "$BUDGET_JITTER" ] || [ "$LOSS" -gt "$BUDGET_LOSS" ]; then
	WITHIN_BUDGET=no
fi
CLEAN=no
if [ ${#LINK[@]} -eq 0 ]; then
	CLEAN=yes
fi
# What a reliable message can take on that link beyond a clean one, ms: the
# worst delay plus three resends, each a further round trip. Every peer
# stays that much longer so what it is waiting for still gets through.
RELIABLE_SLACK=$(((LAG + JITTER) + 3 * (2 * LAG + JITTER)))
lifetime() { # seconds on a clean link
	awk "BEGIN { print $1 + $RELIABLE_SLACK / 1000 }"
}
# Claims of each kind the shooter sends (lagcomp_smoke.gd) and rounds fired.
HONEST_ROUNDS=25
LATE_ROUNDS=10
HOST_ROUNDS=6
HIGH_CLAIMS=10
STALE_CLAIMS=3
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label, mode, lifetime, extra args...
	local label="$1" mode="$2" lifetime="$3"
	shift 3
	"$GODOT" --headless --path "$ROOT" res://tests/manual/lagcomp_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$PORT" "--lifetime=$lifetime" \
		${LINK[@]+"${LINK[@]}"} "$@" \
		>"$LOGS/$label.log" 2>&1 &
}

field() { # line, key
	sed -n "s/.*[ ]$2=\([^ ]*\).*/\1/p" <<<"$1"
}

count_event() { # label, event
	grep -c "event=$2 " "$LOGS/$1.log"
}

lines_with() { # text, pattern
	grep -c -E -- "$2" <<<"$1"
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

percent() { # part, whole
	awk "BEGIN { print ($2 > 0) ? int($1 * 100 / $2) : 0 }"
}

# t=0    host; fires 6 rounds at the rail from t=2, 0.15 s apart.
# t=1    "shooter" joins; fires 25 honest rounds from t=3 to t=9, 0.25 s
#        apart; sends 10 claims aimed high from t=9.5, 0.12 s apart, then 3
#        stale ones at t=10.7; leaves at t=11.
# t=6    "late" joins; fires 10 honest rounds from t=7 to t=10; leaves at t=12.
# t=14   the host leaves. On a conditioned link every peer leaves
#        RELIABLE_SLACK later, still a second apart.
run_peer host host "$(lifetime 14)" --host-shots-at=2
sleep 1
run_peer shooter join "$(lifetime 10)" --honest=2,0.25,"$HONEST_ROUNDS" --cheat-at=8.5
sleep 5
run_peer late join "$(lifetime 6)" --honest=1,0.333,"$LATE_ROUNDS"
wait

SHOOTER_ID="$(field "$(grep 'event=tick ' "$LOGS/shooter.log" | tail -1)" id)"
LATE_ID="$(field "$(grep 'event=tick ' "$LOGS/late.log" | tail -1)" id)"
verdicts() { # peer id
	grep "event=verdict " "$LOGS/host.log" | grep " peer=$1 "
}
HOST_V="$(verdicts 1)"
SHOOTER_V="$(verdicts "$SHOOTER_ID")"
LATE_V="$(verdicts "$LATE_ID")"
# The host takes each peer's claims in the order they were sent: the
# shooter's honest ones first, then the high ones, then the stale ones.
HONEST_N="$(count_event shooter claimed)"
HONEST_V="$(head -n "$HONEST_N" <<<"$SHOOTER_V")"
HIGH_V="$(sed -n "$((HONEST_N + 1)),$((HONEST_N + HIGH_CLAIMS))p" <<<"$SHOOTER_V")"
STALE_V="$(sed -n "$((HONEST_N + HIGH_CLAIMS + 1)),$((HONEST_N + HIGH_CLAIMS + STALE_CLAIMS))p" <<<"$SHOOTER_V")"
LATE_N="$(count_event late claimed)"
HONEST_OK="$(lines_with "$HONEST_V" 'verdict=ACCEPTED ')"
LATE_OK="$(lines_with "$LATE_V" 'verdict=ACCEPTED ')"
# Accepted rewound client claims, and how many of them judging where the rail
# stood when they arrived (the host's check before rewinding) would refuse.
CLIENT_OK_V="$(printf '%s\n%s\n' "$HONEST_V" "$LATE_V" | grep 'verdict=ACCEPTED .* rewound=true ')"
CLIENT_OK="$(lines_with "$CLIENT_OK_V" .)"
NOW_REFUSED=$((CLIENT_OK - $(lines_with "$CLIENT_OK_V" 'would_have=ACCEPTED ')))
POSE_AGES="$(grep 'event=tick ' "$LOGS/shooter.log" | sed -n 's/.* pose_age=\([0-9.]*\) .*/\1/p' | sort -n)"
LEAST_AGE="$(head -1 <<<"$POSE_AGES")"
MOST_AGE="$(tail -1 <<<"$POSE_AGES")"
echo "honest claims accepted: shooter $HONEST_OK of $HONEST_N ($(percent "$HONEST_OK" "$HONEST_N")%)," \
	"late joiner $LATE_OK of $LATE_N ($(percent "$LATE_OK" "$LATE_N")%)"
echo "judged where the rail stood instead: $NOW_REFUSED of $CLIENT_OK accepted rewound claims refused" \
	"($(percent "$NOW_REFUSED" "$CLIENT_OK")%)"
echo "shooter's reported pose age: ${LEAST_AGE:-none} to ${MOST_AGE:-none} s"

check "host judged every claim the shooter made" \
	"$(lines_with "$SHOOTER_V" .)" "$((HONEST_N + HIGH_CLAIMS + STALE_CLAIMS))"
check "no claim aimed above the head or stamped too long ago was accepted" \
	"$(lines_with "$HIGH_V$(printf '\n')$STALE_V" 'verdict=ACCEPTED ')" "0"
if [ "$WITHIN_BUDGET" = yes ]; then
	NEED_HONEST=95
	NEED_LATE=90
	if [ "$CLEAN" = yes ]; then
		NEED_HONEST=100
		NEED_LATE=100
	fi
	check "host fired its rounds at the rail and every one struck" \
		"$(count_event host fired) $(count_event host claimed)" "$HOST_ROUNDS $HOST_ROUNDS"
	check "host's own rounds accepted, on the rewound rail at no pose age" \
		"$(lines_with "$HOST_V" 'verdict=ACCEPTED zone=[a-z]+ rewound=true pose_age=0.000 ')" "$HOST_ROUNDS"
	check "shooter fired every honest round at the rail it drew" \
		"$(count_event shooter fired) $(count_event shooter skipped)" "$HONEST_ROUNDS 0"
	check "every honest round struck the rail where the shooter drew it" "$HONEST_N" "$HONEST_ROUNDS"
	check_true "shooter's honest claims accepted on the rewound rail (at least $NEED_HONEST%)" \
		"$(percent "$HONEST_OK" "$HONEST_N") >= $NEED_HONEST && $(lines_with "$HONEST_V" 'rewound=false') == 0"
	check "claims aimed a metre above the drawn head refused as off aim" \
		"$(lines_with "$HIGH_V" 'verdict=OFF_AIM ')" "$HIGH_CLAIMS"
	check "claims stamped too long ago refused as too far to rewind" \
		"$(lines_with "$STALE_V" 'verdict=REWIND_TOO_FAR ')" "$STALE_CLAIMS"
	check "late joiner fired every honest round at the rail and every one struck" \
		"$(count_event late fired) $(count_event late skipped) $LATE_N" "$LATE_ROUNDS 0 $LATE_ROUNDS"
	check_true "late joiner's honest claims accepted (at least $NEED_LATE%)" \
		"$(percent "$LATE_OK" "$LATE_N") >= $NEED_LATE"
	check_true "shooter reported a pose age, always within 0.06 to 0.37 s" \
		"${LEAST_AGE:--1} >= 0.06 && ${MOST_AGE:-1} <= 0.37"
	check "host judged the honest claims with the shooter's reports, not the 0.06 s default" \
		"$(lines_with "$HONEST_V" 'pose_age=0\.060 ')" "0"
	if [ "$LAG" -ge "$COUNTERFACTUAL_FROM_LAG" ]; then
		check_true "judged where the rail stood when they arrived, at least half would be refused" \
			"$(percent "$NOW_REFUSED" "$CLIENT_OK") >= 50"
	fi
	check "no client showed the rail before its clock was synced" \
		"$(cat "$LOGS/shooter.log" "$LOGS/late.log" | grep 'event=tick ' | grep -c 'clock=false rail=shown')" "0"
	check "clients drew the rail once synced" \
		"$(field "$(grep 'event=tick ' "$LOGS/shooter.log" | tail -1)" rail) $(field "$(grep 'event=tick ' "$LOGS/late.log" | tail -1)" rail)" \
		"shown shown"
	FORGOT="$(grep "event=forgot " "$LOGS/host.log" | grep " peer=$SHOOTER_ID " | tail -1)"
	check "host forgot the shooter's pose ages and trail when it left" \
		"$(field "$FORGOT" peer) $(field "$FORGOT" pose_age) $(field "$FORGOT" trail)" "$SHOOTER_ID 0.060 EMPTY"
fi
check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
