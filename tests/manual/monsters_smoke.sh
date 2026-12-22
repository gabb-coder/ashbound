#!/usr/bin/env bash
# Multi-process monster check: one den of two Ashmaws behind the Wall, the
# host and three clients. At t=3 the stander fires a round into the ground
# this side of the Wall and the pack comes round to look. The walker has
# stepped back 8 m and strafes there, and the host crouches, so the pack,
# which notices a moving or upright player sooner, spots the still stander
# first, howls once and hunts it. The host and the walker shoot the throat
# in every second windup they see, of either monster, at most 4 rounds a
# windup, and let the ones between through so attacks land. A late joiner
# arrives at t=12 and at t=13 fires a round into the ground nearer the pack,
# which brings the Ashmaw not yet hunting to look, and it hunts whoever it
# spots (the howl brings a packmate to look; it joins the hunt once it sees
# them). The stander leaves at 22, the walker at 24, the late joiner at 25
# and the host at 26: the pack takes 7 to 10 s from its first hunt to its
# first bite, so the stander stays long enough to be bitten.
#
# Usage: tests/manual/monsters_smoke.sh   (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every peer receiving everything through a poor connection; the
# timeline stretches to match. Up to 120 ms, 40 ms and 10 % the walker's
# honest claims must be accepted (95 %, 100 % on a clean link); beyond that
# their acceptance is reported only:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/monsters_smoke.sh
# STRESS=24 has the host spawn 24 monsters instead (dens of four) and checks
# only that the run logs its AI cost and no errors or warnings.
# KEEP=1 keeps the logs of a run that passes too.
# A throat hit in a windup must give a light stagger (STAGGER aux=0), as the
# design's check 7 asks: it does though a rifle's throat hit also breaks the
# poise (20 hp x 2.5 x poise scale 2.0 = 100 > 80). STRICT_LIGHT=0 asks only
# for a stagger of either kind.
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47799}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
STRESS="${STRESS:-0}"
STRICT_LIGHT="${STRICT_LIGHT:-1}"
KEEP="${KEEP:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
WITHIN_BUDGET=yes
if [ "$LAG" -gt 120 ] || [ "$JITTER" -gt 40 ] || [ "$LOSS" -gt 10 ]; then
	WITHIN_BUDGET=no
fi
NEED_ACCEPTED=95
[ ${#LINK[@]} -eq 0 ] && NEED_ACCEPTED=100
# What a reliable message can take on that link beyond a clean one, ms: the
# worst delay plus three resends, each a further round trip.
RELIABLE_SLACK=$(((LAG + JITTER) + 3 * (2 * LAG + JITTER)))
at() { # seconds on a clean link, reliable messages waited on by then
	awk "BEGIN { print $1 + $2 * $RELIABLE_SLACK / 1000 }"
}
# The Ashmaw (src/enemies/archetypes/ashmaw.tres): each attack's windup, s,
# by attack index (0 lunge, 1 rake); the least ground between two hunting
# packmates, m; the least time between two windups on one target, s. A
# physics tick, s, and the mean AI time a tick may take, ms.
WINDUP_SECONDS=(1.0 0.8)
MIN_SPACING=1.8
TARGET_WINDUP_GAP=0.6
TICK=0.0167
AI_BUDGET_MS=1.5
# How late a state may reach a peer and still be heard, s: a windup's breath
# in, and anything else (timed_sound_tolerance, late_sound_tolerance).
TIMED_SOUND_TOLERANCE=0.05
LATE_SOUND_TOLERANCE=0.25
# Percept.Kind.THREAT, the aux of an INVESTIGATE of a threat noise.
THREAT_KIND=4
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

# t=0 host; t=1 stander (slot 1); t=1.5 walker (slot 2), which walks back to
# z=8 from t=2 and strafes from t=4; t=3 the stander's threat round; t=4 the
# host crouches; t=6 the host and walker start shooting; t=12 the late
# joiner (slot 3); t=13 its threat round; t=22, 24, 25, 26 the stander,
# walker, late joiner and host leave (a second apart: two leaving at once
# makes Godot's ENet relay log an error). Each time is RELIABLE_SLACK later
# on a conditioned link (the stander's spawn, its threat round and
# everything after wait on reliable messages).
THREAT=$(at 3 1)
# Where the late joiner's threat lands, canonical x,z (m): 6 m short of the
# Wall, on the side the Ashmaw that searched behind it last stood.
LATE_THREAT_POINT=5,-14
# A shot reaches the other peers unreliably (PlayerStateSync._receive_shot),
# so on a link that loses packets each threat is three rounds at the
# rifle's cycle, heard as one, lest the host never hear the only one.
THREAT_ROUNDS=1
[ "$LOSS" != 0 ] && THREAT_ROUNDS=3
# The host holds its fire 0.95 s into a windup (before the 1 s lunge
# strikes), so the walker's rounds, which reach it later, come first.
HOST_ARGS=(--crouch-at="$(at 4 1)" --shoot-from="$(at 6 1)" --shoot-every=2 --shoot-hold=0.95)
[ "$STRESS" != 0 ] && HOST_ARGS+=(--stress-monsters="$STRESS")
LATE_START=$(at 12 1)

run_peer() { # label, mode, start, extra args...
	local label="$1" mode="$2" start="$3"
	shift 3
	"$GODOT" --headless --path "$ROOT" res://tests/manual/monsters_smoke.tscn -- \
		"--$mode" "--label=$label" "--port=$PORT" "--start=$start" \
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

some() { # a count piped in: "yes" if it is not 0
	sed 's/^[1-9][0-9]*$/yes/'
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

percent() { # part, whole
	awk -v a="$1" -v b="$2" 'BEGIN { printf "%d", (b > 0) ? int(100 * a / b) : 0 }'
}

run_peer host host 0 "${HOST_ARGS[@]}" --leave-at="$(at 26 1)"
sleep 1
run_peer stander join 1 --threat-at="$THREAT" --threat-rounds="$THREAT_ROUNDS" \
	--leave-at="$(at 22 1)"
sleep 0.5
run_peer walker join 1.5 --walk-from=2 --walk-to=8 --strafe-from="$(at 4 1)" \
	--shoot-from="$(at 6 1)" --shoot-every=2 --leave-at="$(at 24 1)"
sleep "$(awk "BEGIN { print $LATE_START - 1.5 }")"
run_peer late join "$LATE_START" --threat-at="$(at 13 1)" --threat-point="$LATE_THREAT_POINT" \
	--threat-rounds="$THREAT_ROUNDS" --leave-at="$(at 25 1)"
wait

id_of() { # label
	field "$(grep 'event=session_started ' "$LOGS/$1.log" | tail -1)" id
}
A="$(id_of stander)"
B="$(id_of walker)"
C="$(id_of late)"
echo "stander $A, walker $B, late joiner $C"
CLIENTS=(stander walker late)
AI_TOTAL="$(events host ai_total "" | tail -1)"
MONSTERS="$(events host ai "" | sed -n 's/.* monsters=\([0-9]*\) .*/\1/p' | sort -n | tail -1)"
echo "AI: $(field "$AI_TOTAL" ms) ms a tick on average over $(field "$AI_TOTAL" ticks) ticks," \
	"${MONSTERS:-0} monsters"

if [ "$STRESS" != 0 ]; then
	check "the host ran $STRESS monsters' minds and logged their cost" \
		"${MONSTERS:-0} $([ -n "$(field "$AI_TOTAL" ms)" ] && echo logged)" "$STRESS logged"
	check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"
	[ "$FAILURES" -gt 0 ] && echo "$FAILURES check(s) failed; logs kept in $LOGS" && exit 1
	[ "$KEEP" = 1 ] && echo "logs kept in $LOGS" || rm -rf "$LOGS"
	echo "all checks passed"
	exit 0
fi

check "the stander's threat round brought the pack to look (INVESTIGATE a THREAT)" \
	"$(events host state " state=INVESTIGATE " | grep -c " aux=$THREAT_KIND " | some)" "yes"

# 1. The same monsters everywhere; the late joiner gets each live one with
# the host's health as it joined.
spawned() { # label: monster ids, sorted
	events "$1" spawn "" | sed -n 's/.* monster=\([0-9]*\) .*/\1/p' | sort -u | tr '\n' ' '
}
HOST_SPAWNED="$(spawned host)"
check "the host spawned the den's two monsters" "$(wc -w <<<"$HOST_SPAWNED")" "2"
for label in "${CLIENTS[@]}"; do
	check "$label has the host's monsters" "$(spawned "$label")" "$HOST_SPAWNED"
done
HEALTH_OF='s/.* monster=\([0-9]*\) .*health=\([^ ]*\) .*/\1 \2/p'
ENTRIES="$(events host entry " joiner=$C " | sed -n "$HEALTH_OF" | sort)"
LATE_SPAWNS="$(events late spawn "" | sed -n "$HEALTH_OF" | sort)"
GOT_ALL="$([ -n "$ENTRIES" ] && [ "$ENTRIES" = "$LATE_SPAWNS" ] && echo yes)"
check "the late joiner got every live monster with the host's health as it joined" \
	"${GOT_ALL:-no: '$LATE_SPAWNS' vs '$ENTRIES'}" "yes"

# 2. Every peer applies the host's states, in order, and shows each
# telegraph for as long as the host ran it. The host runs a WINDUP for its
# windup and up to a tick more (it starts the STRIKE on the first tick the
# windup has passed); a client enters each state on the first tick its view
# clock has passed the state's start, up to a tick after it (late), so it
# shows each WINDUP for the host's time give or take a tick. On the view
# clock a client's telegraph is therefore its windup, up to a tick short or
# two ticks long. A state is late (more than two ticks after its start) only
# when it arrives after the view has passed its start: on a link that loses
# packets, a lost reliable message is resent a round trip later, which the
# view delay (sized from the snapshots' jitter) does not cover. Such pairs
# are listed, not judged; without loss there must be none.
states() { # label, monster: STATE@started_at, one a line
	events "$1" state " monster=$2 " \
		| sed -n 's/.* state=\([A-Z]*\) started_at=\([^ ]*\) .*/\1@\2/p'
}
pairs() { # label: each WINDUP and its STRIKE: monster, gap s, the two lates s, aux
	events "$1" state "" | awk '{
		for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
		m = f["monster"]
		if (f["state"] == "STRIKE" && (m in wound)) {
			gap = f["started_at"] - wound[m]
			printf "%s %.4f %.4f %.4f %s\n", m, gap, lag[m], f["late"], aux[m]
		}
		delete wound[m]
		if (f["state"] == "WINDUP") {
			wound[m] = f["started_at"]; lag[m] = f["late"]; aux[m] = f["aux"]
		}
	}'
}
HOST_TIMED="$(pairs host | awk -v tick="$TICK" -v lunge="${WINDUP_SECONDS[0]}" \
	-v rake="${WINDUP_SECONDS[1]}" '{
	n++; over = $2 - ($5 == 0 ? lunge : rake)
	if (over < -0.0005 || over > tick + 0.0005) {
		bad++; printf "host %s: %.4f s over\n", $1, over > "/dev/stderr"
	}
} END { print (n > 0 && !bad) ? "yes" : "no: " bad + 0 " of " n + 0 }' 2>>"$LOGS/pairs.txt")"
check "the host ran each WINDUP for its windup, up to a tick more" "$HOST_TIMED" "yes"
for label in "${CLIENTS[@]}"; do
	SAME=yes
	for monster in $HOST_SPAWNED; do
		HOST_RUN=",$(states host "$monster" | tr '\n' ','),"
		OWN_RUN="$(states "$label" "$monster" | tr '\n' ',')"
		[ -n "$OWN_RUN" ] && [[ "$HOST_RUN" == *",$OWN_RUN"* ]] || SAME="no ($monster)"
	done
	check "$label applied the host's states of each monster, in order, none missed" "$SAME" "yes"
	read -r ON_TIME OFF HELD <<<"$(pairs "$label" | awk -v tick="$TICK" -v who="$label" \
		-v lunge="${WINDUP_SECONDS[0]}" -v rake="${WINDUP_SECONDS[1]}" '{
		shown = $2 + $4 - $3; off = $4 - $3; windup = ($5 == 0) ? lunge : rake
		if ($3 > 2 * tick || $4 > 2 * tick) {
			held++
			printf "%s %s: windup late %.3f s, strike late %.3f s (shown %.3f s of %.1f)\n",
				who, $1, $3, $4, shown, windup > "/dev/stderr"
		} else {
			n++
			if (off < -tick - 0.0005 || off > tick + 0.0005) {
				bad++
				printf "%s %s: %.4f s off the host, shown %.4f s\n", who, $1, off, shown \
					> "/dev/stderr"
			}
		}
	} END { printf "%d %d %d", n, bad, held }' 2>>"$LOGS/pairs.txt")"
	TIMED="$([ $((ON_TIME + HELD)) -gt 0 ] && [ "$OFF" = 0 ] && echo yes)"
	check "$label showed each WINDUP that reached it in time for the host's time (a tick)" \
		"${TIMED:-no: $OFF of $ON_TIME off}" "yes"
	if [ "$LOSS" = 0 ]; then
		check "$label had no WINDUP or STRIKE reach it after its view time" "$HELD" "0"
	fi
done

if [ -s "$LOGS/pairs.txt" ]; then
	echo "WINDUP/STRIKE pairs off, or with a state that reached a client late:"
	cat "$LOGS/pairs.txt"
fi

# 3. Attacks happen, at most two wind up at once, and windups on one target
# start TARGET_WINDUP_GAP apart.
for state in WINDUP STRIKE RECOVER; do
	check "the host's monsters went into $state" \
		"$(events host state " state=$state " | count | some)" "yes"
done
check "at most two monsters wound up at once" "$(events host state "" | awk '{
	for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
	if (f["state"] == "WINDUP") winding[f["monster"]] = 1; else delete winding[f["monster"]]
	n = 0; for (m in winding) n++; if (n > most) most = n
} END { print (most <= 2) ? "yes" : "no: " most }')" "yes"
check "windups on one target started at least ${TARGET_WINDUP_GAP} s apart" \
	"$(events host windup_start "" | awk -v gap="$TARGET_WINDUP_GAP" '{
	for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
	if ((f["peer"] in last) && f["at"] - last[f["peer"]] < gap - 0.0005) bad++
	last[f["peer"]] = f["at"]
} END { print bad ? "no: " bad : "yes" }')" "yes"

# 4. Hunting packmates keep apart.
SPACED="$(events host spacing "" | awk -v least="$MIN_SPACING" '{
	for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
	if (f["hunting"] >= 2) { n++; if (low == "" || f["min"] < low) low = f["min"] }
} END { printf "%d %s", n, low == "" ? "-" : low }')"
echo "samples with two hunting: ${SPACED% *}, closest ${SPACED#* } m"
check "hunting packmates were sampled together, never under ${MIN_SPACING} m apart" \
	"$(awk -v least="$MIN_SPACING" '{ print ($1 > 0 && $2 >= least) ? "yes" : "no" }' \
	<<<"$SPACED")" "yes"

# 5. One howl for the pack's engagement, before its first hunt.
HOWLS="$(events host state " state=HOWL " | count)"
FIRST_HUNT_LINE="$(grep -n 'event=state .* state=HUNT ' "$LOGS/host.log" | head -1 | cut -d: -f1)"
HOWL_LINE="$(grep -n 'event=state .* state=HOWL ' "$LOGS/host.log" | head -1 | cut -d: -f1)"
check "the pack howled exactly once, before its first hunt" \
	"$HOWLS $([ "${HOWL_LINE:-0}" -gt 0 ] && [ "${HOWL_LINE:-0}" -lt "${FIRST_HUNT_LINE:-0}" ] \
	&& echo yes)" \
	"1 yes"

# Every peer hears what it is shown: one breath in for each WINDUP it entered
# in time to finish the breath by the commit, one howl for each HOWL, and
# paws. What came too late for its sound is shown in silence.
for label in host "${CLIENTS[@]}"; do
	voices() { events "$label" voice "" | grep -c -E " sound=($1) "; }
	in_time() { # state, the most it may be late, s
		events "$label" state " state=$1 " | awk -v most="$2" '{
			for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
			if (f["late"] <= most) n++
		} END { print n + 0 }'
	}
	SHOWN="$(in_time WINDUP "$TIMED_SOUND_TOLERANCE") $(in_time HOWL "$LATE_SOUND_TOLERANCE")"
	check "$label heard a breath in for each WINDUP, each HOWL, and paws" \
		"$(voices 'ashmaw_inhale|ashmaw_hiss') $(voices ashmaw_howl) $(voices ashmaw_step)" \
		"$SHOWN 1"
done

# 6. The stander is bitten, and every peer sees the same health for it.
hurts() { # label: the stander's health below full, in order
	events "$1" health " peer=$A " | sed -n 's/.* hp=\([^ ]*\) .*/\1/p' | grep -v '^100.0$' \
		| tr '\n' ' '
}
HOST_HURTS="$(hurts host)"
echo "the stander's health on the host: ${HOST_HURTS:-full throughout}"
HUNTED="$(events host state " state=HUNT " | grep -c " aux=$A " | some)"
check "the stander was hunted and hurt" "$HUNTED $([ -n "$HOST_HURTS" ] && echo yes)" "yes yes"
for label in walker late; do
	check "$label saw the stander's health as the host did" "$(hurts "$label")" "$HOST_HURTS"
done
# The stander itself may leave before the host's last change reaches it:
# it must have seen, in order, every change the host made a reliable
# message's worst delay (and a tick) before it left, and no other.
LEFT_S="$(field "$(events stander leaving "" | tail -1)" s)"
DUE="$(events host health " peer=$A " | awk -v by="$LEFT_S" -v slack="$RELIABLE_SLACK" \
	-v tick="$TICK" '{
	for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
	if (f["hp"] != "100.0" && f["s"] <= by - slack / 1000 - tick) printf "%s ", f["hp"]
}')"
OWN_HURTS="$(hurts stander)"
SAW_OWN="$([[ "$HOST_HURTS" == "$OWN_HURTS"* ]] && [[ "$OWN_HURTS" == "$DUE"* ]] && echo yes)"
check "the stander saw its own health as the host did, up to when it left" \
	"${SAW_OWN:-no: '$OWN_HURTS' ('$DUE' due)}" "yes"

# 7. The walker's honest claims on monsters are accepted (one on a monster
# the host had already killed, or reaching the host after the walker left,
# is refused, rightly, and not counted); a throat hit in a windup staggers.
B_LEFT="$(grep -n "event=left .* peer=$B " "$LOGS/host.log" | head -1 | cut -d: -f1)"
STAYED="$(grep -n "event=verdict .* peer=$B " "$LOGS/host.log" \
	| awk -F: -v left="${B_LEFT:-0}" 'left == 0 || $1 < left' | cut -d: -f2-)"
VERDICTS="$(grep -v 'verdict=TARGET_DEAD ' <<<"$STAYED" | grep .)"
JUDGED="$(count <<<"$VERDICTS")"
[ -z "$VERDICTS" ] && JUDGED=0
ACCEPTED="$(grep -c 'verdict=ACCEPTED ' <<<"$VERDICTS")"
REFUSED="$(grep -v 'verdict=ACCEPTED ' <<<"$VERDICTS" | sed -n 's/.* verdict=\([A-Z_]*\) .*/\1/p' \
	| sort | uniq -c | tr -s ' \n' ' ')"
echo "the walker's claims accepted: $ACCEPTED of $JUDGED ($(percent "$ACCEPTED" "$JUDGED")%)," \
	"$(grep -c 'verdict=TARGET_DEAD ' <<<"$STAYED") on a dead monster and" \
	"$(($(events host verdict " peer=$B " | count) - $(grep -c . <<<"$STAYED"))) after it left" \
	"not counted; refused: ${REFUSED:-none}"
if [ "$WITHIN_BUDGET" = yes ]; then
	check "the walker's honest claims accepted (at least $NEED_ACCEPTED%)" \
		"$([ "$JUDGED" -gt 0 ] && [ "$(percent "$ACCEPTED" "$JUDGED")" -ge "$NEED_ACCEPTED" ] \
		&& echo yes)" "yes"
fi
STAGGERS="$(awk -v walker="$B" '/event=struck / && / zone=throat / && / state=WINDUP / {
	for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
	hit[f["monster"]] = (f["by"] == walker) ? "walker" : "host"; next }
	/event=state / {
	for (i = 1; i <= NF; i++) { split($i, kv, "="); f[kv[1]] = kv[2] }
	m = f["monster"]
	if (m in hit) { if (f["state"] == "STAGGER") print hit[m] "->aux=" f["aux"]; delete hit[m] }
}' "$LOGS/host.log" | sort | uniq -c | tr -s ' \n' ' ')"
echo "throat hits in a windup, by the stagger that followed: ${STAGGERS:-none}"
check "a throat hit in a windup staggered the monster" \
	"$([ -n "$STAGGERS" ] && echo yes)" "yes"
# The host's own rounds come after the commit, so they break the poise
# (aux=1). The walker's meet the pose before it, whenever they reach the
# host; on a lossy link they may reach it only after the host's.
if [ "$STRICT_LIGHT" = 1 ]; then
	check "no throat hit of the walker's in a windup gave a heavy stagger" \
		"$(grep -c 'walker->aux=1' <<<"$STAGGERS")" "0"
	LIGHT="$(grep -c 'walker->aux=0' <<<"$STAGGERS")"
	if [ "$LIGHT" = 0 ] && [ "$LOSS" != 0 ]; then
		echo "not seen in this run: a light stagger (the walker's rounds came after the host's)"
	else
		check "a throat hit in a windup gave a light stagger (STAGGER aux=0)" "$LIGHT" "1"
	fi
fi

# 8. When the stander leaves, the host's AI forgets it everywhere: every
# monster's perception no longer remembers it, and no member holds a token
# on it.
LEFT_LINE="$(grep -n "event=left .* peer=$A " "$LOGS/host.log" | head -1 | cut -d: -f1)"
for from in perception pack_coordinator strike_judge; do
	check "the host's $from forgot the stander" \
		"$(grep -c "event=forget peer=$A from=$from" "$LOGS/host.log" | some)" "yes"
done
check "no monster still remembered the stander" \
	"$(grep "event=forget peer=$A from=perception" "$LOGS/host.log" | grep -c -v ' remembered=false')" "0"
check "no member still held a token on the stander" \
	"$(grep "event=forget peer=$A from=pack_coordinator" "$LOGS/host.log" | grep -c -v ' tokens=0')" "0"
check "no state named the stander after it left" \
	"$([ -n "$LEFT_LINE" ] && tail -n +"$LEFT_LINE" "$LOGS/host.log" | grep 'event=state ' \
	| grep -c " aux=$A ")" "0"

# 9. The minds' cost.
check "the minds took at most $AI_BUDGET_MS ms a tick on average" \
	"$(awk -v ms="$(field "$AI_TOTAL" ms)" -v most="$AI_BUDGET_MS" \
	'BEGIN { print (ms != "" && ms <= most) ? "yes" : "no" }')" "yes"

# 10.
check "no errors or warnings logged" "$(cat "$LOGS"/*.log | grep -c -E 'ERROR|WARNING')" "0"

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
[ "$KEEP" = 1 ] && echo "logs kept in $LOGS" || rm -rf "$LOGS"
echo "all checks passed"
