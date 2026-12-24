#!/usr/bin/env bash
# Chapter 1 played together, in the real yard and in real time (some five
# minutes): a host, a guest, a friend who comes late and leaves with a lid
# in their hands, and a host who does the same; the guest finishes alone.
# What each does stands in story_smoke.gd.
#
# Checked: all of them see the same steps, vents, lids and animals; what
# someone leaves with can be picked up; and nothing is lost with the host.
#
# Usage: tests/manual/story_smoke.sh      (set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with a stand-in for a poor connection between the peers:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/story_smoke.sh
# Set STILLS to a folder (absolute) for a picture of what the guest sees
# every few seconds, or with FILMED=host the host; that needs xvfb-run.
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47828}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
STILLS="${STILLS:-}"
FILMED="${FILMED:-guest}"
UNTIL="${UNTIL:-420}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0

run_peer() { # role, start
	local screen=("$GODOT" --headless) more=()
	if [ "$1" = "$FILMED" ] && [ -n "$STILLS" ]; then
		screen=(xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --audio-driver Dummy
			--resolution 960x540 --rendering-method gl_compatibility)
		more=("--stills=$STILLS" --every=3)
	fi
	"${screen[@]}" --path "$ROOT" res://tests/manual/story_smoke.tscn -- \
		"--role=$1" "--port=$PORT" "--start=$2" "--until=$UNTIL" \
		${LINK[@]+"${LINK[@]}"} ${more[@]+"${more[@]}"} >"$LOGS/$1.log" 2>&1 &
}

count() { # role, pattern of an event
	grep -c -E "event=$2 " "$LOGS/$1.log"
}

order() { # role, pattern: the events that match, in order
	grep -o -E "event=($2) " "$LOGS/$1.log" | sed 's/event=//' | tr -d '\n' | sed 's/ $//'
}

field() { # line, key
	sed -n "s/.*[ ]$2=\([^ ]*\).*/\1/p" <<<"$1"
}

after() { # role, event, seconds: its first tick that long after the event was first logged
	awk -v e="event=$2 " -v wait="$3" 'match($0, / t=[0-9.]+/) {
		t = substr($0, RSTART + 3, RLENGTH - 3) + 0
		if (from == "" && index($0, e)) from = t
		if (from != "" && t >= from + wait && index($0, "event=tick ")) { print; exit }
	}' "$LOGS/$1.log"
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

animals() { # roles: how many ids have more than one number, or none, among them while together
	local role
	for role in "$@"; do
		grep 'online=true' "$LOGS/$role.log" | grep -o -E 'event=animal:[0-9=]+'
	done | sort -u | awk -F'[:=]' '{ n[$3]++; if ($4 == 0) bad++ }
		END { for (id in n) if (n[id] > 1) bad++; print bad + 0 }'
}

run_peer host 0
sleep 1
run_peer guest 1
# The late one comes once Vent Two is sealed.
SECONDS=2
until grep -q 'event=vent.two:lidded ' "$LOGS/host.log" || [ "$SECONDS" -gt "$UNTIL" ]; do
	sleep 0.5
done
run_peer late "$SECONDS"
wait

check "the guest sees every step, in order, and finishes" "$(order guest 'step:[a-z_]+|finished')" \
	"step:walk_in step:lid_two step:lid_five step:lid_six step:peg step:end_card finished"
check "the host sees the same as long as it is there" "$(order host 'step:[a-z_]+|left')" \
	"step:lid_two step:lid_five step:lid_six left"
check "host and guest pack Vent Two together" "$(count host hold:pack.vent.two:2)" \
	"$(count guest hold:pack.vent.two:2)"
check "and finish it both" "$(count host finished:pack.vent.two:2) $(count guest finished:pack.vent.two:2)" "1 1"

# Counted from when it is told of the vent, however long it takes to load.
LATE="$(after late vent.two:lidded 0.5)"
check "the late one finds Vent Two dark, its lid on it, and all that was said" \
	"$(field "$LATE" lights | cut -d';' -f1) $(field "$LATE" lids | cut -d';' -f1) $([ "$(field "$LATE" lines)" -ge 4 ] && echo said)" \
	"0.0 -7,-20 said"
check "every animal has the same number for everyone" "$(animals host guest late)" "0"
check "there were some to compare" "$([ "$(count guest 'animal:[0-9]+=[0-9]+')" -ge 3 ] && echo yes)" "yes"

DROPPED="$(order host 'carry:lid.b:[-0-9.,]+' | cut -d' ' -f1)"
check "the late one leaves with a lid" "$(count late leaves) $(count late carry:lid.b:carried)" "1 1"
check "it lies where they stood" "$(awk -F'[:,]' '{ print ($3 + 6) ^ 2 + ($4 - 6) ^ 2 < 9 }' <<<"$DROPPED")" "1"
check "for the guest too, who picks it up and seals Vent Five with it" \
	"$(order guest 'carry:lid.b:[-0-9.,]+' | cut -d' ' -f1) $(count guest vent.five.lid:lid.b) $(count guest vent.five:lidded)" \
	"$DROPPED 1 1"

check "the host leaves with the last lid" "$(count host leaves) $(count host carry:lid.c:carried)" "1 1"
ALONE="$(after guest loaded 1)"
check "the guest goes on alone, told so, at the same step" \
	"$(count guest ended:host_disconnected) $(field "$ALONE" online) $(field "$ALONE" card) $(field "$ALONE" step)" \
	"1 false true lid_six"
check "two vents are still dark, the third burns, its lid is back on the sledge" \
	"$(field "$ALONE" lights) $(field "$ALONE" lids | cut -d';' -f1,2)" "0.0;0.0;1.0 -7,-20;1,11"
check "it seals Vent Six by itself" "$(count guest vent.six:lidded)" "1"
check "every line has been said once" \
	"$(order guest 'line:[a-z_]+' | tr ' ' '\n' | sort | uniq -d | wc -l | tr -d ' ') $(field "$(grep 'event=finished ' "$LOGS/guest.log")" lines)" "0 10"

check "the host believed every step of everyone" \
	"$(field "$(grep 'event=leaves ' "$LOGS/host.log")" refused)" "0"
# The two that are let pass are the software renderer's, when filmed.
for role in host guest late; do
	check "$role: no errors or warnings logged" "$(grep -E 'ERROR|WARNING' "$LOGS/$role.log" | grep -c -v -E 'V-Sync|SSAO')" "0"
done
grep -E 'event=finished ' "$LOGS/guest.log" | sed 's/.* t=\([0-9.]*\).*/took \1 s/'

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
