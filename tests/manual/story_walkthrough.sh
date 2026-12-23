#!/usr/bin/env bash
# Chapter 1 played by one scripted player, from the start screen to the end
# card, in the real main scene and in real time (some 15 minutes for all):
#
#   plain     the ordinary way, and back to the menu from the end card
#   fall      everybody falls at Vent Six; and it stays in the yard at the end
#   carry_on  goes on in a fresh scene, as by someone whose host has left,
#             while Vent Six is packed
#   from_far  STORY is pressed 600 m out, with 20 health; until Vent Five
#   and_back  free roam, the story until Vent Five, and free roam again
#
# Checked: every step, cue and line comes once and in order; a practice shot
# at Corrie before the first lid brings no animal, and no pack comes before
# its lid; no animal comes in where the player could see it; neither falling
# nor another host ends the chapter or stops it; and free roam is afterwards
# as it was before.
#
# Usage: tests/manual/story_walkthrough.sh [plain] [fall] ...
# (all by default; set GODOT to the Godot 4 binary, ARGS to more arguments
# for story_walkthrough.gd)
#
# To see it as the player does, a picture every 3 s:
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 960x540 \
#     --rendering-method gl_compatibility res://tests/manual/story_walkthrough.tscn \
#     -- --stills=/tmp/pictures --every=3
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
		--until=700 "$@" $ARGS >"$LOGS/$name.log" 2>&1
}

count() { # name, pattern of an event
	grep -c -E "event=$2 " "$LOGS/$1.log"
}

order() { # name, pattern: the events that match, in order
	grep -o -E "event=($2) " "$LOGS/$1.log" | sed 's/event=//' | tr -d '\n' | sed 's/ $//'
}

field() { # name, event, nth, key: from the details of an event
	grep "event=$2 " "$LOGS/$1.log" | sed -n "$3p" | sed -n "s/.* $4=\([^ ]*\) .*/\1/p"
}

before() { # name, one, other: whether the first `one` comes before the first `other`, in the story
	sed '1,/event=loaded /d' "$LOGS/$1.log" | awk -v one="event=$2 " -v other="event=$3 " '
		index($0, other) { exit } index($0, one) { found = 1; exit }
		END { print found ? "yes" : "no" }'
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

check_start() { # name: what holds from the start on
	local name="$1"
	check "$name: STORY brings a fresh yard, the menu shut" \
		"$(field "$name" loaded 1 menu) $(field "$name" loaded 1 at) $(field "$name" loaded 1 hp)" "false -10,100 100"
	check "$name: dropping Corrie counted, and brought nobody" \
		"$(before "$name" practised spawned) $(grep 'event=vent.two:set ' "$LOGS/$name.log" | grep -c 'corrie=1')" "yes 1"
	check "$name: Two's animals only once its lid is on" \
		"$(before "$name" vent.two:set spawned)" "yes"
	check "$name: no animal comes in where it can be seen" \
		"$(sed '1,/event=loaded /d;/event=leaves_the_story /,$d' "$LOGS/$name.log" | grep 'event=spawned ' | grep -c 'seen=true')" "0"
	check "$name: no errors or warnings logged" "$(grep -c -E 'ERROR|WARNING' "$LOGS/$name.log")" "0"
}

check_all() { # name: what holds however it is played to its end
	local name="$1" line
	check_start "$name"
	check "$name: reaches the end card, and answers it" "$(count "$name" finished)" "1"
	check "$name: every step once, in order" "$(order "$name" 'step:[a-z_]+')" \
		"step:lid_two step:lid_five step:lid_six step:peg step:end_card"
	for line in $LINES; do
		check "$name: line $line once" "$(count "$name" "line:$line")" "1"
	done
	check "$name: Six's animals only once its lid is on" "$(before "$name" vent.six:set fetcher.4:met)" "yes"
}

[ $# -eq 0 ] && set -- plain fall carry_on from_far and_back
for name in "$@"; do
	echo "--- $name"
	case "$name" in
	plain)
		run plain
		check_all plain
		check "plain: every cue once" "$(order plain 'cue\.[a-z_]+' | tr ' ' '\n' | sort | uniq -c | awk '$1 != 1' | wc -l | tr -d ' ') \
$(order plain 'cue\.[a-z_]+' | wc -w | tr -d ' ')" "0 10"
		check "plain: back to the menu" "$(field plain answered 1 menu)" "true"
		# Three at Two, three at Six, and then those of the first three that live.
		check "plain: all who live come, and none who was killed" "$(sed '1,/event=loaded /d' "$LOGS/plain.log" | grep -c 'event=spawned ')" \
			"$((9 - $(killed_at_two plain)))"
		;;
	fall)
		run fall --fall-at=lid_six --stay
		check_all fall
		check "fall: went down, woke, and it was counted" \
			"$(count fall downed) $(count fall woke) $(grep 'event=finished ' "$LOGS/fall.log" | grep -c 'fallen=1')" "1 1 1"
		check "fall: the lid came off and went on again" "$(order fall 'vent.six:(open|set|lidded)')" \
			"vent.six:set vent.six:open vent.six:set vent.six:lidded"
		check "fall: Six's animals were called again" "$(count fall cue.pack_six)" "2"
		check "fall: stays in the yard, and can move" \
			"$(field fall answered 1 menu) $(field fall answered 1 playing)" "false true"
		;;
	carry_on)
		run carry_on --carry-on-at=lid_six:set
		check_all carry_on
		check "carry_on: a fresh scene, once" "$(count carry_on loaded)" "2"
		check "carry_on: Six's fight came again, Two's did not" \
			"$(count carry_on cue.pack_six) $(count carry_on cue.pack_two)" "2 1"
		;;
	from_far)
		run from_far --from-far --stop-at=lid_five
		check "from_far: is 512 m out and hurt" \
			"$(field from_far starts 1 hp) $([ "$(field from_far starts 1 origin)" -gt 500 ] && echo far)" "20 far"
		check_start from_far
		check "from_far: seals Two" "$(count from_far stopped)" "1"
		;;
	and_back)
		run and_back --free-at=lid_five
		check_start and_back
		check "and_back: is asked again before the story goes" "$(field and_back asked 1 text)" \
			"PRESS_AGAIN_TO_END_THE_STORY"
		check "and_back: free roam was alive" \
			"$(field and_back yard 1 level) $([ -n "$(field and_back yard 1 animals)" ] && echo animals)" "false animals"
		for key in lights glow haze drones animals level places; do
			check "and_back: as before: $key" "$(field and_back yard 2 "$key")" "$(field and_back yard 1 "$key")"
		done
		;;
	*)
		echo "there is no walkthrough '$name'"
		exit 2
		;;
	esac
	grep -E 'event=(finished|stopped) ' "$LOGS/$name.log" | sed 's/.* t=\([0-9.]*\).*/took \1 s/'
done

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
