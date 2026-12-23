#!/usr/bin/env bash
# Chapter 1 played by one scripted player, from the walk in to the end card,
# in the real main scene and in real time (some four minutes): the ordinary
# way; once with everybody falling at Vent Six; and once carried on in a
# fresh scene, as by someone whose host has left, while Vent Six is packed.
#
# Checked: every step, cue and line comes once and in order; a practice shot
# at Corrie before the first lid brings no animal, and no pack comes before
# its lid; no animal comes in where the player could see it; and falling, or
# another host, neither ends the chapter nor stops it.
#
# What the story level still lacks is stood in for and named at the end.
#
# Usage: tests/manual/story_walkthrough.sh [plain] [fall] [carry_on]
# (all three by default; set GODOT to the Godot 4 binary, ARGS to more
# arguments for story_walkthrough.gd, such as --press-e)
set -u

GODOT="${GODOT:-godot}"
ARGS="${ARGS:-}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0
LINES="rim_station walk_softly start_with_two heard_that let_them_go yard_is_a_roof \
they_built_down then_it_burned closing_a_grave good_reading"

run() { # name, extra args...
	local name="$1"
	shift
	# shellcheck disable=SC2086
	"$GODOT" --headless --path "$ROOT" res://tests/manual/story_walkthrough.tscn -- \
		--until=600 "$@" $ARGS >"$LOGS/$name.log" 2>&1
}

count() { # name, pattern of an event
	grep -c -E "event=$2 " "$LOGS/$1.log"
}

order() { # name, pattern: the events that match, in order
	grep -o -E "event=($2) " "$LOGS/$1.log" | sed 's/event=//' | tr -d '\n' | sed 's/ $//'
}

before() { # name, one, other: whether the first `one` comes before the first `other`
	awk -v one="event=$2 " -v other="event=$3 " '
		index($0, other) { exit } index($0, one) { found = 1; exit }
		END { print found ? "yes" : "no" }' "$LOGS/$1.log"
}

killed_at_two() { # name: how many of the first three died before Six's lid
	sed '/event=vent.six:set /,$d' "$LOGS/$1.log" | grep -c -E 'event=fetcher\.[123]:killed '
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

check_all() { # name: what holds however it is played
	local name="$1" line
	check "$name: reaches the end card" "$(count "$name" finished)" "1"
	check "$name: every step once, in order" "$(order "$name" 'step:[a-z_]+')" \
		"step:lid_two step:lid_five step:lid_six step:peg step:end_card"
	for line in $LINES; do
		check "$name: line $line once" "$(count "$name" "line:$line")" "1"
	done
	check "$name: dropping Corrie counted, and brought nobody" \
		"$(before "$name" practised spawned) $(grep 'event=vent.two:set ' "$LOGS/$name.log" | grep -c 'corrie=1')" "yes 1"
	check "$name: Two's animals only once its lid is on" "$(before "$name" vent.two:set spawned)" "yes"
	check "$name: Six's animals only once its lid is on" "$(before "$name" vent.six:set fetcher.4:met)" "yes"
	check "$name: no animal comes in where it can be seen" \
		"$(grep 'event=spawned ' "$LOGS/$name.log" | grep -c 'seen=true')" "0"
	# The two at exit are the engine's, over story_condition.gd.
	check "$name: no errors or warnings logged" "$(grep -E 'ERROR|WARNING' "$LOGS/$name.log" |
		grep -c -v -E 'instances leaked at exit|1 resources still in use at exit')" "0"
}

[ $# -eq 0 ] && set -- plain fall carry_on
for name in "$@"; do
	echo "--- $name"
	case "$name" in
	plain)
		run plain
		check_all plain
		check "plain: every cue once" "$(order plain 'cue\.[a-z_]+' | tr ' ' '\n' | sort | uniq -c | awk '$1 != 1' | wc -l | tr -d ' ') \
$(order plain 'cue\.[a-z_]+' | wc -w | tr -d ' ')" "0 10"
		# Three at Two, three at Six, and then those of the first three that live.
		check "plain: all who live come, and none who was killed" "$(count plain spawned)" \
			"$((9 - $(killed_at_two plain)))"
		;;
	fall)
		run fall --fall-at=lid_six
		check_all fall
		check "fall: went down, woke, and it was counted" \
			"$(count fall downed) $(count fall woke) $(grep 'event=finished ' "$LOGS/fall.log" | grep -c 'fallen=1')" "1 1 1"
		check "fall: the lid came off and went on again" "$(order fall 'vent.six:(open|set|lidded)')" \
			"vent.six:set vent.six:open vent.six:set vent.six:lidded"
		check "fall: Six's animals were called again" "$(count fall cue.pack_six)" "2"
		;;
	carry_on)
		run carry_on --carry-on-at=lid_six:set
		check_all carry_on
		check "carry_on: a fresh scene, once" "$(count carry_on loaded)" "2"
		check "carry_on: Six's fight came again, Two's did not" \
			"$(count carry_on cue.pack_six) $(count carry_on cue.pack_two)" "2 1"
		;;
	*)
		echo "there is no walkthrough '$name'"
		exit 2
		;;
	esac
	echo "stood in for: $(order "$name" 'stand_in:[A-Za-z]+' | tr ' ' '\n' | sort -u | sed 's/stand_in://' | tr '\n' ' ')"
	grep 'event=finished ' "$LOGS/$name.log" | sed 's/.* t=\([0-9.]*\).*/took \1 s/'
done

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
