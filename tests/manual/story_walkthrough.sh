#!/usr/bin/env bash
# The story played by one scripted player, from the start screen to the end
# card, in the real main scene and in real time (some 35 minutes for all).
# Chapter 1, some 15 of them:
#
#   plain     the ordinary way, and back to the menu from the end card
#   fall      everybody falls at Vent Six; and it stays in the yard at the end
#   carry_on  goes on in a fresh scene, as by someone whose host has left,
#             while Vent Six is packed
#   from_far  STORY is pressed 600 m out, with 20 health; until Vent Five
#   and_back  free roam, the story until Vent Five, and free roam again
#
# Chapter 2, Cold Acre, started from the menu:
#
#   acre        raises the fallen man, searches the house, rings the water
#               house, looks at the coat, reads the note, and leaves
#   acre_run    sprints all the way: past the fallen man, to the hooks, and
#               through the yard to the coat without calling anything off it
#   acre_note   goes from the ledge to the note first, and then does the rest
#   acre_fall   lets the animals of the yard have it, once
#   acre_kill   shoots the animals of the yard before it looks at the coat
#   acre_still  does not move while the wind blows
#   acre_carry  goes on in a fresh scene from the house, as by someone whose
#               host has left
#   both        Chapter 1, GO ON from its end card, and Chapter 2
#
# Checked: every step, cue and line comes once and in order; a practice shot
# at Corrie before the first lid brings no animal, and no pack comes before
# its lid; no animal comes in where the player could see it; neither falling
# nor another host ends the chapter or stops it; and free roam is afterwards
# as it was before. In Chapter 2 also: a crew that fell wakes at the last
# Standing Man with every animal whole and back; those beaten come back for
# the wind, the killed do not; no step is refused.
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
ACRE_STEPS="step:fallen_man step:uphill step:house step:tile_yard step:marks step:note step:wind step:end_card"
# Whatever is done first.
ACRE_LINES="line:too_far line:coats_gone line:one_of_them line:note_walking line:note_seven \
line:still_alive line:day_twelve"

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

check_acre() { # name, steps before it: what holds however Chapter 2 is played to its end
	local name="$1"
	check "$name: reaches the end card, and answers it" "$(count "$name" finished)" "1"
	check "$name: every step once, in order" "$(order "$name" 'step:[a-z_]+')" "${2:-}$ACRE_STEPS"
	check "$name: Pask speaks of the coats, of the one who wore his, and of the note, once each" \
		"$(order "$name" 'line:(too_far|coats_gone|one_of_them|still_alive|day_twelve)')" \
		"$(echo "$ACRE_LINES" | sed 's/line:note_[a-z]* //g')"
	check "$name: the crew is read the note after she has said so" \
		"$(order "$name" 'line:[a-z_]+' | grep -c -E "${ACRE_LINES#* * }\$")" "1"
	check "$name: no step was refused" "$(count "$name" refused)" "0"
	check "$name: every other cue once" "$(order "$name" 'cue\.(at_[a-z]+|far_howl|sheet|wind)' | tr ' ' '\n' | sort | uniq -d | wc -l | tr -d ' ')" "0"
	check "$name: no errors or warnings logged" "$(grep -c -E 'ERROR|WARNING' "$LOGS/$name.log")" "0"
	[ -z "$(field "$name" stand_ins 1 for)" ] || echo "note  $name: stand-ins for $(field "$name" stand_ins 1 for)"
}

once_put() { # name: the first tick after it was put somewhere, for it may have gone on by then
	sed '1,/event=woke /d' "$LOGS/$1.log" | grep 'event=tick ' | head -1
}

between() { # name, event, event: whole seconds from the first of one to the first of the other
	awk -v one="event=$2 " -v other="event=$3 " '
		function at() { match($0, / t=[0-9.]+/); return substr($0, RSTART + 3, RLENGTH - 3) + 0 }
		index($0, one) && !from { from = at() } index($0, other) && from { print int(at() - from); exit }
	' "$LOGS/$1.log"
}

[ $# -eq 0 ] && set -- plain fall carry_on from_far and_back \
	acre acre_run acre_note acre_fall acre_kill acre_still acre_carry both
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
		# One lying at its den in sight of the player gets up where it is, so
		# those that answer are counted and not those that are made.
		check "plain: all who live come, and none who was killed" "$(sed '1,/event=loaded /d' "$LOGS/plain.log" | grep -c -E 'event=fetcher\.[0-9]:met ')" \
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
	acre)
		run acre --chapter=ch2
		check_acre acre
		check "acre: the man, the tin, the coat and the note, once each" \
			"$(order acre '(man.three|tin|coat|note.tag):[a-z]+' | sed 's/^man.three:down.*silent //')" \
			"man.three:up tin:rung coat:seen note.tag:read"
		check "acre: nobody fell" "$(count acre downed)" "0"
		;;
	acre_run)
		run acre_run --chapter=ch2 --way=run
		check_acre acre_run
		check "acre_run: left the fallen man lying, and saw the coat and the note" \
			"$(count acre_run man.three:up) $(count acre_run coat:seen) $(count acre_run note.tag:read)" "0 1 1"
		;;
	acre_note)
		run acre_note --chapter=ch2 --way=note
		check_acre acre_note
		check "acre_note: the note read first is printed there, and ends nothing" \
			"$(order acre_note '(note.tag:read|line:note_[a-z]+|step:tile_yard)')" \
			"note.tag:read line:note_walking line:note_seven step:tile_yard line:note_walking line:note_seven"
		;;
	acre_fall)
		run acre_fall --chapter=ch2 --way=fall
		check_acre acre_fall
		check "acre_fall: went down and woke" "$(count acre_fall downed) $(count acre_fall woke)" "1 1"
		check "acre_fall: at the last Standing Man" \
			"$(once_put acre_fall | grep -c -E ' at=-5(4[6-9]|5[0-9]|6[0-9]),-(599|60[0-9]) ')" "1"
		check "acre_fall: all three animals are back as it gets up" \
			"$(once_put acre_fall | grep -c 'animals=3')" "1"
		;;
	acre_kill)
		run acre_kill --chapter=ch2 --way=kill
		check_acre acre_kill
		check "acre_kill: somebody was killed, and nobody comes back from that" \
			"$([ "$(count acre_kill 'fetcher\.[789]:killed')" -gt 0 ] && echo yes) $(order acre_kill 'fetcher\.[789]:killed' | tr ' ' '\n' | sort | uniq -d | wc -l | tr -d ' ')" "yes 0"
		;;
	acre_still)
		run acre_still --chapter=ch2 --way=still
		check_acre acre_still
		check "acre_still: the wind lets it go after two minutes" "$(between acre_still step:wind step:end_card | grep -c -E '^(119|120|121)$')" "1"
		;;
	acre_carry)
		run acre_carry --chapter=ch2 --carry-on-at=house
		check_acre acre_carry
		check "acre_carry: a fresh scene, once, at the last Standing Man" \
			"$(count acre_carry loaded) $(field acre_carry loaded 2 at | grep -c -E '^-54[6-9],-(599|60[0-4])$')" "2 1"
		;;
	both)
		run both --go-on --until=1200
		check_start both
		check_acre both "step:lid_two step:lid_five step:lid_six step:peg step:end_card step:walk_out "
		check "both: in one scene" "$(count both loaded)" "1"
		check "both: put at the start, whole and with a full weapon" \
			"$(once_put both | grep -c -E 'hp=100 .*rounds=120 .*at=-1(7[0-9]|8[0-9]|9[0-9]),-3[0-3][0-9] ')" "1"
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
