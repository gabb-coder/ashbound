#!/usr/bin/env bash
# Multi-process open world check: three copies of the real main scene, far
# apart on streamed ground. The host stands off the arena. It sends the first
# client (the "runner") 440 m out, which runs 120 m further, over a shift of
# its world origin, and fires at a hill and at something that stands on land
# nobody has loaded. A late joiner watches from the arena,
# is sent 620 m out the other way, is put down there and respawns in the
# arena. Then the runner leaves, the late joiner and the host.
#
# Checked: every peer has the host's ground, to the last bit, and the same
# height where it is solid as where it is only worked out; the host keeps
# solid ground round all three and lets go of it when they are gone; nobody
# ever reached ground that was not ready, or was refused an honest step; the
# others see the runner on the ground all the way; a round far out lands in
# one place on every peer, and so does one that something solid stops there;
# leaving keeps the world.
#
# Usage: tests/manual/world_smoke.sh      (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every peer receiving everything through a poor connection:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/world_smoke.sh
#
# With CHEAT=speed, teleport, fly or under the runner's peer moves its player
# as no body could, part of the way into the run. The host has to put it back
# where it last was in earnest, and believe it again from there:
#   CHEAT=speed tests/manual/world_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47801}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
CHEAT="${CHEAT:-}"
EXTRA=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	EXTRA+=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
# What the host may find wrong with each kind of cheat.
case "$CHEAT" in
"") ;;
speed) REASONS="TOO_FAST TELEPORT" ;;
teleport) REASONS="TELEPORT" ;;
fly) REASONS="HOVERING TOO_HIGH" ;;
under) REASONS="UNDERGROUND" ;;
*)
	echo "CHEAT is speed, teleport, fly or under, not '$CHEAT'"
	exit 2
	;;
esac
[ -n "$CHEAT" ] && EXTRA+=("--cheat=$CHEAT") && echo "cheat: $CHEAT"
# How far off the ground feet may be seen, m: a body on a slope stands a few
# centimetres above the point under its middle, and one seen from updates cuts
# across the dips between two of them.
ON_GROUND=0.15
# Two peers' word on one place or height agree within this, m.
SAME_PLACE=0.05
SAME_HEIGHT=0.002
# A peer still running after this long is stuck, s.
LONGEST=200
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # label
	timeout "$LONGEST" "$GODOT" --headless --path "$ROOT" res://tests/manual/world_smoke.tscn -- \
		"--part=$1" "--label=$1" "--port=$PORT" ${EXTRA[@]+"${EXTRA[@]}"} \
		>"$LOGS/$1.log" 2>&1 &
}

await() { # label, event: until it is logged, for a minute at most
	local tries=0
	until grep -q "event=$2 " "$LOGS/$1.log" || [ "$tries" -ge 600 ]; do
		sleep 0.1
		tries=$((tries + 1))
	done
}

lines() { # label, event
	grep "event=$2 " "$LOGS/$1.log"
}

first() { # label, event
	lines "$1" "$2" | head -1
}

last() { # label, event
	lines "$1" "$2" | tail -1
}

from_to() { # label, event, later event: the lines from one to the other
	sed -n "/event=$2 /,/event=$3 /p" "$LOGS/$1.log" | grep 'SMOKE '
}

field() { # line or lines, key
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

check_true() { # description, awk condition
	check "$1" "$(awk "BEGIN { print ($2) ? \"yes\" : \"no ($2)\" }")" "yes"
}

spread() { # numbers, one to a line: the largest less the smallest, or 1e9
	awk '/nan/ { bad = 1 } NR == 1 { lo = hi = $1 } { lo = $1 < lo ? $1 : lo; hi = $1 > hi ? $1 : hi }
		END { printf "%.4f", (NR > 1 && !bad) ? hi - lo : 1e9 }'
}

worst() { # numbers, one to a line: the one furthest from 0, without its sign
	awk '{ v = $1 < 0 ? -$1 : $1; w = v > w ? v : w } END { printf "%.3f", NR ? w : 1e9 }'
}

apart() { # line, peer id, other line, peer id: m between two places
	awk -v a="$(field "$1" "x$2") $(field "$1" "y$2") $(field "$1" "z$2")" \
		-v b="$(field "$3" "x$4") $(field "$3" "y$4") $(field "$3" "z$4")" 'BEGIN {
		n = split(a, p, " "); m = split(b, q, " ")
		if (n < 3 || m < 3) { print 1e9; exit }
		printf "%.3f", sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 + (p[3] - q[3]) ^ 2) }'
}

run_peer host
await host tick
run_peer runner
await runner runs
run_peer late
wait

R="$(field "$(first runner runs)" id)"
L="$(field "$(last late leaving)" id)"
echo "runner $R, late joiner $L"
START="$(first runner runs)"

# 1. One world.
GROUND="$(field "$(first host tick)" ground)"
check "the clients started on other ground than the host's" \
	"$(field "$(first runner tick)" ground | grep -c -v "$GROUND") $(field "$(first late tick)" ground | grep -c -v "$GROUND")" "1 1"
check "every peer had the host's ground from joining to the end, and kept it after leaving" \
	"$(field "$(for label in host runner late; do lines "$label" leaving; lines "$label" solo; done)" ground | sort | uniq -c | xargs)" \
	"6 $GROUND"
for place in 0 1 2; do
	HEIGHTS="$(field "$(cat "$LOGS"/*.log | grep " ground=$GROUND ")" "h$place")"
	check_true "place $place is as high on every peer, whether it is solid there or worked out" \
		"$(spread <<<"$HEIGHTS") <= $SAME_HEIGHT"
done

# 2. The run.
SENT="$(first host sent_runner)"
check_true "the host sent the runner far out, and believes it is there" \
	"$(apart "$SENT" "$R" "$START" "$R") < 1"

if [ -z "$CHEAT" ]; then
	RAN="$(first runner ran)"
	check_true "the runner ran 120 m over the hills" "$(apart "$START" "$R" "$RAN" "$R") > 118"
	check "its origin shifted once on the way, the host's never" \
		"$(($(field "$RAN" shifts) - $(field "$START" shifts))) $(field "$(last host leaving)" shifts)" "1 0"
	check_true "its feet were on the ground all the way" \
		"$(field "$(from_to runner runs ran)" "c$R" | worst) < $ON_GROUND"
	check_true "the host saw its feet on the ground all the way" \
		"$(field "$(from_to host sent_runner run_over)" "c$R" | worst) < $ON_GROUND"
	OUT_THERE="$(sed -n '/event=tick /p' "$LOGS/late.log" | grep " z$R=[3-9][0-9][0-9]")"
	check_true "so did the late joiner, for as long as it was there" \
		"$(wc -l <<<"$OUT_THERE") > 6 && $(field "$OUT_THERE" "c$R" | worst) < $ON_GROUND"
	check_true "the host and the late joiner see it where it stopped" \
		"$(apart "$RAN" "$R" "$(first host run_over)" "$R") < $SAME_PLACE && $(apart "$RAN" "$R" "$(tail -1 <<<"$OUT_THERE")" "$R") < $SAME_PLACE"
	check "there was solid ground under it on the host at every tick of the run" \
		"$(field "$(first host run_over)" gaps)" "$(field "$SENT" gaps)"

	# 3. A round fired at a hill nobody has loaded.
	SHARED=0 STRAY=0
	for fired in $(field "$(lines runner struck | grep " by=$R ")" fired); do
		OWN="$(lines runner struck | grep -F " fired=$fired ")"
		for label in host late; do
			SEEN="$(lines "$label" struck | grep -F " fired=$fired ")"
			[ -n "$SEEN" ] || continue
			SHARED=$((SHARED + 1))
			[ "$(awk "BEGIN { print $(apart "$OWN" "" "$SEEN" "") <= $SAME_PLACE }")" = 1 ] || STRAY=$((STRAY + 1))
		done
	done
	STRUCK="$(first runner struck)"
	check_true "the runner's rounds struck a hillside more than 200 m off" \
		"$(awk -v x="$(field "$STRUCK" x)" -v z="$(field "$STRUCK" z)" -v px="$(field "$RAN" "x$R")" -v pz="$(field "$RAN" "z$R")" \
			'BEGIN { printf "%.1f", x == "" ? 0 : sqrt((x - px) ^ 2 + (z - pz) ^ 2) }') > 200"
	check_true "the others saw them land in the same places ($SHARED sightings)" "$SHARED >= 2 && $STRAY == 0"

	AIMED="$(first runner aims_at_wall)"
	STOPPED="$(from_to runner aims_at_wall leaving | grep "event=struck " | grep " by=$R " | sed -n 1p)"
	check_true "a round fired at something solid that nobody has loaded was stopped by it" \
		"$(field "$STOPPED" on | grep -c '^Far_') == 1 && $(apart "$AIMED" "" "$STOPPED" "") < 3"
	for label in host late; do
		SEEN="$(lines "$label" struck | grep -F " fired=$(field "$STOPPED" fired) ")"
		# On a poor link a shot fired may never be told of.
		[ -n "$SEEN" ] || { [ "$LOSS" != 0 ] && continue; }
		check_true "$label saw it stopped there, by the same" \
			"$(apart "$STOPPED" "" "$SEEN" "") <= $SAME_PLACE && \"$(field "$SEEN" on)\" == \"$(field "$STOPPED" on)\""
	done

	# 4. Ground round all three, and only as long as they are there.
	SPREAD="$(first host spread_out)"
	check "with all three far apart, the host kept all the ground round each" \
		"$(field "$SPREAD" round1) $(field "$SPREAD" "round$R") $(field "$SPREAD" "round$L")" "yes yes yes"
	check "that is nine chunks each" \
		"$(field "$SPREAD" near0) $(field "$SPREAD" near1) $(field "$SPREAD" near2)" "9 9 9"
	BACK="$(first host late_is_back)"
	check "the late joiner respawned in the arena, and its ground out there went; the runner's stayed" \
		"$(field "$BACK" "y$L" | sed 's/^-0/0/') $(field "$BACK" near2) $(field "$BACK" near1)" "0.00 0 9"
	check "the runner kept only its own ground" \
		"$(field "$(last runner leaving)" near0) $(field "$(last runner leaving)" near1) $(field "$(last runner leaving)" near2)" "0 9 0"
	check "nobody's movement was refused" "$(field "$(last host leaving)" refused)" "0"
	check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"
else
	CAUGHT="$(first host sent_back)"
	check "the host refused what it did, and sent it back once" \
		"$(field "$(first host refused)" reason | grep -c -w -E "${REASONS// /|}") $(lines host sent_back | wc -l)" "1 1"
	check_true "it went back to a place on the way it had come in earnest" \
		"$(apart "$(first runner cheats)" "$R" "$CAUGHT" "") < 30 && $(apart "$(first runner put_back)" "$R" "$CAUGHT" "") < 0.5"
	# It may be put down a little above whatever held it up, and drop.
	check_true "it stood on the ground there" \
		"$(field "$(from_to runner put_back leaving | tail -n +5)" "c$R" | worst) < $ON_GROUND"
	END="$(first runner leaving)"
	check_true "it walked on from there" "$(apart "$CAUGHT" "" "$END" "$R") > 5"
	for label in host late; do
		SEEN="$(lines "$label" tick | grep " x$R=" | tail -1)"
		check_true "$label saw it where it ended up" "$(apart "$SEEN" "$R" "$END" "$R") < $SAME_PLACE"
	done
	check "nothing it did after that was refused" \
		"$(field "$(last host leaving)" refused)" "$(field "$CAUGHT" refused)"
	check "no errors were logged, nor any warning but the host's of sending it back" \
		"$(cat "$LOGS"/*.log | grep -E 'ERROR|WARNING' | grep -c -v "Player $R is sent back")" "0"
fi

# 5. Leaving.
GONE="$(first host runner_gone)"
check "the host let go of the runner's ground when it left, and kept its own" \
	"$(field "$GONE" near1) $(field "$GONE" near0) $(field "$GONE" "x$R")" "0 9 "
SOLO="$(first runner solo)"
check_true "leaving left the runner standing where it was" \
	"$(apart "$(first runner leaving)" "$R" "$SOLO" 1) < $SAME_PLACE && $(field "$SOLO" c1 | worst) < $ON_GROUND"
check "it has the ground round it to itself" "$(field "$SOLO" round1) $(field "$SOLO" count)" "yes 1"
check "nobody ever reached ground that was not ready" \
	"$(field "$(cat "$LOGS"/*.log | grep 'event=solo ')" late | sort | uniq -c | xargs)" "3 0"
check "every peer got to the end of its part" \
	"$(cat "$LOGS"/*.log | grep -c 'event=solo ') $(cat "$LOGS"/*.log | grep -c -E 'event=(gave_up|start_failed) ')" "3 0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
