#!/usr/bin/env bash
# Multi-process player health check. The host hits one player (the
# "target") three times, each time past its full health. The first time a
# teammate (the "medic") walks over and revives it. The second time nobody
# does: it bleeds out, dies and respawns, and the other peers draw the
# respawn as one cut with no burst of footfalls; a late joiner arrives while
# it is down and learns every player's health and timers as the host has
# them. The third time the medic starts a revive and disconnects in the
# middle of it, and the host calls the revive off. Every peer sees each hit
# with the same bleed-out time, draws the target lying down, and hears the
# hurt, downed and revive sounds of what happened while it was there.
#
# Usage: tests/manual/health_smoke.sh     (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every peer receiving everything through a poor connection; the
# timeline stretches to match:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/health_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47798}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
# What a reliable message can take on that link beyond a clean one, ms: the
# worst delay plus three resends, each a further round trip.
RELIABLE_SLACK=$(((LAG + JITTER) + 3 * (2 * LAG + JITTER)))
# The target starts only once the medic has joined: every time below is this
# much later than it says, s.
JOIN_SLACK=2.5
at() { # seconds on a clean link, reliable messages waited on by then
	awk "BEGIN { print $JOIN_SLACK + $1 + $2 * $RELIABLE_SLACK / 1000 }"
}
# The rules in tests/manual/fast_player_health.tres: s a downed player has
# while a teammate is up (the host logs the hit up to 2 ms after taking it),
# s a revive takes, and hp it gives back.
BLEED_OUT=5
BLEED_FROM=4.998
REVIVE=2
REVIVED_HEALTH=30
# m between respawn points along +x, in peer id order; m another player may
# stand from a point and not keep a respawn off it; m from one update to the
# next that is drawn as a cut (RemoteViewSettings.player_snap_distance).
RESPAWN_SPACING=2
RESPAWN_CLEARANCE=0.9
SNAP_DISTANCE=5
# The downed stance (PlayerStance.Kind), its eye height (m), and how late the
# host may notice a timer is up (s: a physics tick and a millisecond).
DOWNED_STANCE=5
DOWNED_EYE=0.45
TICK_SLACK=0.05
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

# t=0     host. t=1 medic joins, on spawn slot 1 (2 m from the host);
#         t=1.5 target joins, on slot 2 (2 m further along).
# t=3     the host hits the target. Until t=6.5 the medic revives anyone
#         down; a revive takes 2 s. A second after it is up the target
#         walks forward for 2.5 s, about 10 m.
# t=10    the host hits it again. It bleeds out at 15 and respawns at 17 on
#         its respawn point (or a later one, if someone stands on its own),
#         at least 5 m from where it fell.
# t=11    "late" joins, while it is down.
# t=19    the host hits it again where it respawned. The medic walks over,
#         starts a revive and leaves a second after the host lets it.
# t=22, 23, 24  target, late, host leave, a second apart (two leaving in the
#         same instant makes Godot's ENet relay log an error).
# On a conditioned link each time is RELIABLE_SLACK later for each reliable
# message waited on by then.
D1=$(at 3 1)
MEDIC_UNTIL=$(at 6.5 3)
D2=$(at 10 4)
LATE_START=$(at 11 4)
D3=$(at 19 6)
MEDIC_GIVES_UP=$(at 21 9)
TARGET_LEAVES=$(at 22 9)
LATE_LEAVES=$(at 23 9)
HOST_LEAVES=$(at 24 9)

run_peer() { # label, mode, start, extra args...
	local label="$1" mode="$2" start="$3"
	shift 3
	"$GODOT" --headless --path "$ROOT" res://tests/manual/health_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$PORT" "--start=$start" --fast-timers \
		${LINK[@]+"${LINK[@]}"} "$@" \
		>"$LOGS/$label.log" 2>&1 &
}

field() { # line, key
	sed -n "s/.*[ ]$2=\([^ ]*\).*/\1/p" <<<"$1"
}

events() { # label, event, text the line must hold
	grep "event=$2 " "$LOGS/$1.log" | grep -F -- "$3"
}

count() { # lines piped in
	grep -c .
}

pick() { # line number: that line of what is piped in
	sed -n "$1p"
}

nearest_other() { # tick line, peer id: m from that player to the nearest other in it
	awk -v line="$1" -v me="$2" 'BEGIN {
		n = split(line, parts, " ")
		for (i = 1; i <= n; i++) if (parts[i] ~ /^[xz][0-9]+=/) {
			eq = index(parts[i], "=")
			id = substr(parts[i], 2, eq - 2)
			at[substr(parts[i], 1, 1), id] = substr(parts[i], eq + 1)
			ids[id] = 1
		}
		best = -1
		for (id in ids) if (id != me) {
			d = sqrt((at["x", id] - at["x", me]) ^ 2 + (at["z", id] - at["z", me]) ^ 2)
			if (best < 0 || d < best) best = d
		}
		printf "%.2f", best }'
}

line_of() { # label, a whole line of its log
	grep -n -x -F -- "$2" "$LOGS/$1.log" | head -1 | cut -d: -f1
}

before() { # label, line, later line: "yes" if both are logged, in that order
	local first second
	first="$(line_of "$1" "$2")" second="$(line_of "$1" "$3")"
	[ -n "$2" ] && [ -n "$3" ] && [ "${first:-0}" -lt "${second:-0}" ] && echo yes || echo no
}

between() { # a, b, low, high: "yes" if a - b is from low to high, give or
	# take half a millisecond, the precision times are logged to
	awk -v a="$1" -v b="$2" -v lo="$3" -v hi="$4" 'BEGIN { d = a - b
		print (a != "" && b != "" && d >= lo - 0.0005 && d <= hi + 0.0005) ? "yes" : "no" }'
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

run_peer host host 0 --damage-at="$D1,$D2,$D3" --leave-at="$HOST_LEAVES"
sleep 1
run_peer medic join 1 --medic="$D1-$MEDIC_UNTIL,$D3-$MEDIC_GIVES_UP" --leave-after-revives=2 \
	--leave-at="$MEDIC_GIVES_UP"
sleep 0.5
# The host tells them apart by the order they join in, and a lossy link can
# hold the medic up: wait for it, for 2 s at most (JOIN_SLACK leaves room for that).
LATER=0
until grep -q 'event=condition .*from=NONE to=ALIVE' <(grep -v 'peer=1 ' "$LOGS/host.log") ||
	[ "$LATER" -ge 20 ]; do
	sleep 0.1
	LATER=$((LATER + 1))
done
TARGET_START="$(awk "BEGIN { print 1.5 + $LATER * 0.1 }")"
run_peer target join "$TARGET_START" --walk-away=2.5 --leave-at="$TARGET_LEAVES"
sleep "$(awk "BEGIN { print $LATE_START - $TARGET_START }")"
run_peer late join "$LATE_START" --leave-at="$LATE_LEAVES"
wait

id_of() { # label
	field "$(grep 'event=session_started ' "$LOGS/$1.log" | tail -1)" id
}
A="$(id_of medic)"
B="$(id_of target)"
C="$(id_of late)"
echo "medic $A, target $B, late joiner $C"

# 1. Down three times, with the same bleed-out time on every peer there.
HITS="$(events host damaged " peer=$B ")"
check "the host's three hits on the target all landed" "$(grep -c 'accepted=true ' <<<"$HITS")" "3"
HOST_DOWNS="$(events host condition " peer=$B from=ALIVE to=DOWNED ")"
for k in 1 2 3; do
	SEEN="$(for label in host medic target; do events "$label" condition " peer=$B from=ALIVE to=DOWNED " | pick "$k"; done)"
	[ "$k" = 3 ] && SEEN="$SEEN$(printf '\n%s' "$(events late condition " peer=$B from=ALIVE to=DOWNED ")")"
	TIMERS="$(field "$SEEN" timer | sort -n)"
	check "hit $k: the host gave the target ${BLEED_OUT} s, and every peer there saw the same time (1 ms)" \
		"$(between "$(field "$(pick "$k" <<<"$HOST_DOWNS")" timer)" "$(field "$(pick "$k" <<<"$HITS")" s)" "$BLEED_FROM" "$BLEED_OUT") $(between "$(tail -1 <<<"$TIMERS")" "$(head -1 <<<"$TIMERS")" 0 0.001) $(count <<<"$TIMERS")" \
		"yes yes $([ "$k" = 3 ] && echo 4 || echo 3)"
done

# 2. The first revive.
for label in host medic target; do
	START="$(events "$label" revive " target=$B reviver=$A " | head -1)"
	UP="$(events "$label" condition " peer=$B from=DOWNED to=ALIVE " | head -1)"
	check "$label saw the medic revive the target over ${REVIVE} s, then the target up at ${REVIVED_HEALTH} hp" \
		"$(between "$(field "$START" ends)" "$(field "$START" started)" "$REVIVE" "$REVIVE") $(field "$UP" health) $(before "$label" "$START" "$UP")" \
		"yes $REVIVED_HEALTH yes"
done

# 3. Bleeding out and respawning: on the respawn point for the target's place
# in the sorted roster, or a later one if another player stood on it.
INDEX="$(printf '%s\n' 1 "$A" "$B" "$C" | sort -n | grep -n -x -- "$B" | cut -d: -f1)"
OWN_X="$(awk "BEGIN { printf \"%.2f\", ($INDEX - 1) * $RESPAWN_SPACING }")"
BACK="$(events host respawned " peer=$B " | head -1)"
POINT="$(field "$BACK" x) $(field "$BACK" z)"
check "the host respawned the target on a respawn point, its own (x $OWN_X) or a later one" \
	"$(awk -v x="$(field "$BACK" x)" -v z="$(field "$BACK" z)" -v own="$OWN_X" -v gap="$RESPAWN_SPACING" \
		'BEGIN { k = x / gap; print (x != "" && z == 0 && k - int(k) < 0.001 && x >= own) ? "yes" : "no" }')" "yes"
# The host's third tick after it, 1 to 1.5 s on: by then the host draws the
# target where its own peer moved it, even on a slow link, and nobody has
# moved off for the next hit.
SETTLED="$(sed -n "$(line_of host "$BACK"),\$p" "$LOGS/host.log" | grep 'event=tick ' | pick 3)"
check "the target came back clear of every other player (${RESPAWN_CLEARANCE} m)" \
	"$(field "$SETTLED" "x$B") $(between "$(nearest_other "$SETTLED" "$B")" 0 "$RESPAWN_CLEARANCE" 1000)" \
	"$(field "$BACK" x) yes"
DIED="$(events host condition " peer=$B from=DOWNED to=DEAD " | head -1)"
check "the host let the target bleed out when its time was up, not before" \
	"$(between "$(field "$DIED" s)" "$(field "$(pick 2 <<<"$HOST_DOWNS")" timer)" 0 "$TICK_SLACK")" "yes"
for label in host medic target late; do
	DIED="$(events "$label" condition " peer=$B from=DOWNED to=DEAD " | head -1)"
	BACK="$(events "$label" respawned " peer=$B " | head -1)"
	check "$label saw the target die, then respawn at its point (x z: $POINT)" \
		"$(before "$label" "$DIED" "$BACK") $(field "$BACK" x) $(field "$BACK" z)" "yes $POINT"
done
PLACED="$(events target placed "" | head -1)"
check "the target's own peer moved it to its respawn point" "$(field "$PLACED" x) $(field "$PLACED" z)" "$POINT"
# From its first death to its second, if any: on a slow link the third hit
# can bleed out and respawn before the target leaves.
first_death() { # label
	awk -v peer=" peer=$B " '/event=died / && index($0, peer) { deaths++ } deaths == 1' "$LOGS/$1.log"
}
for label in host medic late; do
	JUMPS="$(first_death "$label" | grep 'event=jump ' | grep -F " peer=$B ")"
	STEPS="$(first_death "$label" | grep 'event=after_jump ' | grep -F " peer=$B " | head -1)"
	check "$label drew the respawn as one cut of at least ${SNAP_DISTANCE} m, with no footfall in 0.3 s" \
		"$(count <<<"$JUMPS") $(between "$(field "$(head -1 <<<"$JUMPS")" distance)" 0 "$SNAP_DISTANCE" 1000) $(field "$STEPS" steps)" \
		"1 yes 0"
done

# 4. The late joiner's catch-up.
LATE_SESSION="$(sed -n '/event=session_started /,$p' "$LOGS/late.log")"
for peer in 1 "$A" "$B" "$C"; do
	ENTRY="$(events host entry " joiner=$C peer=$peer ")"
	LEARNT="$(grep 'event=condition ' <<<"$LATE_SESSION" | grep -F " peer=$peer " | head -1)"
	check "late joiner first learnt player $peer as the host had it: condition, health, timer" \
		"$(field "$LEARNT" to) $(field "$LEARNT" health) $(field "$LEARNT" timer)" \
		"$(field "$ENTRY" condition) $(field "$ENTRY" health) $(field "$ENTRY" timer)"
done
check "late joiner joined while the target was down, and learnt so before anything else of it" \
	"$(field "$(events host entry " joiner=$C peer=$B ")" condition) $(field "$(grep 'event=condition ' <<<"$LATE_SESSION" | grep -F " peer=$B " | head -1)" from)" \
	"DOWNED NONE"
check "late joiner raised no downing or revive for what it learnt" \
	"$(events late downed " peer=$B " | count) $(events late revived "" | count)" "1 0"

# 5. The medic leaves mid-revive.
START="$(events host revive " target=$B reviver=$A " | pick 2)"
CANCEL="$(events host revive " target=$B reviver=0 " | tail -1)"
check "the medic left a second after the host let it start its second revive" \
	"$(field "$(events medic leaving "")" reason)" "revive"
# PlayerHealth hears of the departure before this smoke does, so a revive
# called off as the medic leaves is logged just before the host's "left".
LEFT="$(events host left " peer=$A entry=none ")"
check "the host called that revive off as the medic left, before it was done, and dropped its entry" \
	"$(before host "$START" "$CANCEL") $(before host "$CANCEL" "$LEFT") $(between "$(field "$START" ends)" "$(field "$CANCEL" s)" 0.001 "$REVIVE")" \
	"yes yes yes"
for label in target late; do
	check "$label saw the medic's second revive start, then called off" \
		"$(before "$label" "$(events "$label" revive " target=$B reviver=$A " | tail -1)" "$(events "$label" revive " target=$B reviver=0 " | tail -1)")" \
		"yes"
done
check "only the first revive was ever completed" \
	"$(events host revived " peer=$B " | count) $(events target revived " peer=$B " | count)" "1 1"

# Sounds: hurt and downed are made by the target, revives by the medic.
noises() { # label
	echo "$(events "$1" noise " set=player_hurt maker=$B " | count)" \
		"$(events "$1" noise " set=player_downed maker=$B " | count)" \
		"$(events "$1" noise " set=player_revive maker=$A " | count)" \
		"$(events "$1" noise "" | count)"
}
for label in host medic target; do
	check "$label heard every hurt, downing and revive start, and no other player sound" "$(noises "$label")" "3 3 2 8"
done
check "late joiner heard only the hurt, downing and revive start after it joined" "$(noises late)" "1 1 1 3"

# Every peer draws the target lying down.
for label in host medic target late; do
	check "$label drew the target down, at downed eye height" \
		"$(grep -c " s$B=$DOWNED_STANCE e$B=$DOWNED_EYE " "$LOGS/$label.log" | sed 's/^[1-9][0-9]*$/yes/')" "yes"
done

check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
