#!/usr/bin/env bash
# Chapter 2 by several friends, each a process of its own:
#
#   on     Chapter 1 is over for a host and three guests: one is up, one is
#          dead, one is in the menu. The host goes on, and everybody walks
#   wander_farm, wander_three
#          as the host goes on a friend is far up the valley already, at the
#          farm or by the fallen man: nobody is spared the walk for that
#   apart  the host stands in the yard, 900 m away, while a guest goes
#          through the house, over the tiles and along the marks to the note
#   join   a friend joins in the tile yard, with three Standing Men down, and
#          another once the wind blows
#   left_house, left_wind
#          the host leaves then, and the guest ends the chapter alone
#   fall   the animals of the yard get both of them
#
# Usage: tests/manual/story_acre_smoke.sh [on] [apart] ...
# (all by default, some eight minutes; set GODOT to the Godot 4 binary)
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with a stand-in for a poor connection between the peers:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/story_acre_smoke.sh
set -u

GODOT="${GODOT:-godot}"
PORT="${PORT:-47834}"
LAG="${LAG:-0}"
JITTER="${JITTER:-0}"
LOSS="${LOSS:-0}"
LINK=()
if [ "$LAG" != 0 ] || [ "$JITTER" != 0 ] || [ "$LOSS" != 0 ]; then
	LINK=("--lag=$LAG" "--jitter=$JITTER" "--loss=$LOSS")
	echo "link: ${LAG} ms delay, up to ${JITTER} ms jitter, ${LOSS}% loss"
fi
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOGS="$(mktemp -d)"
FAILURES=0
# How long a friend is waited for, s.
PATIENCE=60

run_peer() { # part, role, extra args...
	local part="$1" role="$2"
	shift 2
	"$GODOT" --headless --path "$ROOT" res://tests/manual/story_acre_smoke.tscn -- \
		"--part=${part%%_*}" "--role=$role" "--port=$PORT" \
		${LINK[@]+"${LINK[@]}"} "$@" >"$LOGS/$part.$role.log" 2>&1 &
}

wait_for() { # part, role, event: until that peer has logged it
	local tries=$((PATIENCE * 5))
	until grep -q "event=$3 " "$LOGS/$1.$2.log" 2>/dev/null; do
		tries=$((tries - 1))
		if [ "$tries" -le 0 ]; then
			check "$1: $2 comes as far as $3" "no" "yes"
			return
		fi
		sleep 0.2
	done
}

count() { # part, role, pattern of an event
	grep -c -E "event=$3 " "$LOGS/$1.$2.log"
}

field() { # part, role, event, key: of the first such event
	grep -E "event=$3 " "$LOGS/$1.$2.log" | head -1 | sed -n "s/.* $4=\([^ ]*\).*/\1/p"
}

check() { # description, actual, expected
	if [ "$2" = "$3" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1 (got '$2', expected '$3')"
		FAILURES=$((FAILURES + 1))
	fi
}

near() { # x,z, x,z, m: whether the first is within so much of the second
	echo "$1,$2,$3" | awk -F, '{ print (($1 - $3) ^ 2 + ($2 - $4) ^ 2 <= $5 ^ 2) ? "yes" : "no" }'
}

knows_all() { # part, guest, event: whether the host has had the very story it had then
	local revision values
	revision="$(field "$1" "$2" "$3" revision)"
	values="$(field "$1" "$2" "$3" values)"
	grep -q " revision=$revision values=$values " "$LOGS/$1.host.log" && echo yes || echo no
}

check_part() { # part, roles...: what holds in every part
	local part="$1" role
	shift
	for role in "$@"; do
		check "$part: $role comes to its end" "$(count "$part" "$role" finished)" "1"
		check "$part: no step of $role was refused" "$(field "$part" "$role" finished refused)" "0"
		# Whoever sends in the very frame a friend leaves is told so by ENet.
		check "$part: $role logs no errors or warnings" \
			"$(grep -v 'Unable to send packet on channel 0, max channels: 0' "$LOGS/$part.$role.log" \
				| grep -c -E 'ERROR|WARNING')" "0"
	done
}

[ $# -eq 0 ] && set -- on wander_farm wander_three apart join left_house left_wind fall
for part in "$@"; do
	echo "--- $part"
	case "$part" in
	on)
		run_peer on host --players=4
		wait_for on host session
		# The host lets the first who comes die.
		run_peer on dead
		wait_for on dead session
		run_peer on up
		run_peer on menu
		wait
		check_part on host dead up menu
		check "on: the first guest is dead as the host goes on" "$(count on dead 'died:[0-9]+')" "1"
		for role in host dead up menu; do
			check "on: $role is put at the start once, whole and with a full weapon" \
				"$(count on "$role" put) $(near "$(field on "$role" there at)" -175,-303 6) $(field on "$role" there hp) $(field on "$role" there rounds)" \
				"1 yes 100 $(field on host all_in rounds)"
			check "on: $role had shot before that" \
				"$([ "$(field on "$role" shot rounds)" -lt "$(field on host all_in rounds)" ] && echo yes)" "yes"
			check "on: $role is in Chapter 2 with its end card down" \
				"$(field on "$role" there chapter) $(field on "$role" there step) $(field on "$role" there card)" "ch2 walk_out false"
		done
		check "on: each at a place of their own" \
			"$(for role in host dead up menu; do field on "$role" there at; done | sort -u | wc -l | tr -d ' ')" "4"
		for role in dead up menu; do
			check "on: $role knows the host's story" "$(knows_all on "$role" there)" "yes"
		done
		for role in host dead up; do
			check "on: $role can walk" "$(near "$(field on "$role" walked at)" "$(field on "$role" there at)" 10)" "no"
		done
		check "on: whoever is in the menu stays in it" "$(field on menu there menu)" "true"
		;;
	wander_farm | wander_three)
		at="-605,-590"
		[ "$part" = wander_three ] && at="-340,-440"
		run_peer "$part" host "--at=$at"
		wait_for "$part" host session
		run_peer "$part" guest
		wait
		check_part "$part" host guest
		check "$part: the friend was up there" "$(near "$(field "$part" guest wandered at)" "$at" 6)" "yes"
		for role in host guest; do
			check "$part: $role is at the start, with the whole walk ahead" \
				"$(near "$(field "$part" "$role" there at)" -175,-303 6) $(field "$part" "$role" there chapter) $(field "$part" "$role" there step)" \
				"yes ch2 walk_out"
			check "$part: no step has gone by for $role" "$(count "$part" "$role" 'step:(fallen_man|uphill|house)')" "0"
		done
		;;
	apart)
		run_peer apart host --step=house
		wait_for apart host session
		run_peer apart guest --until=140
		wait
		check_part apart host guest
		check "apart: the host is in the yard all the while" "$(near "$(field apart host finished at)" 0,0 60)" "yes"
		check "apart: the guest starts at the last Standing Man" "$(near "$(field apart guest settled at)" -547,-601 6)" "yes"
		check "apart: every step on the way once, for both" \
			"$(for role in host guest; do count apart "$role" 'step:(tile_yard|marks|note)'; done | tr '\n' ' ')" "3 3 "
		check "apart: the guest sees the coat and reads the note" \
			"$(count apart host 'coat:seen') $(count apart host 'note.tag:read')" "1 1"
		;;
	join)
		run_peer join host --step=tile_yard
		wait_for join host session
		run_peer join early
		wait_for join host wind_blows
		run_peer join late --until=60
		wait
		check_part join host early late
		check "join: each is put at the last Standing Man" \
			"$(near "$(field join early settled at)" -547,-601 6) $(near "$(field join late settled at)" -547,-601 6)" "yes yes"
		check "join: each at a place of their own" \
			"$([ "$(field join early settled at)" != "$(field join late settled at)" ] && echo yes)" "yes"
		check "join: early comes in the tile yard, late in the wind" \
			"$(field join early settled step) $(field join late settled step)" "tile_yard wind"
		for role in early late; do
			check "join: $role knows the host's story, moments and all" "$(knows_all join "$role" settled)" "yes"
			check "join: $role has as many drones on the ground as the host" \
				"$(field join "$role" settled down)" "$(field join host all_in down)"
		done
		check "join: early hears the wind come" "$(field join early finished step)" "wind"
		;;
	left_house | left_wind)
		run_peer "$part" host "--step=${part#left_}"
		wait_for "$part" host session
		run_peer "$part" guest --until=220
		wait
		check_part "$part" host guest
		check "$part: the guest is told, and goes on in one scene of its own" \
			"$(count "$part" guest ended:host_disconnected) $(count "$part" guest loaded)" "1 1"
		check "$part: from the same step, at the last Standing Man" \
			"$(field "$part" guest loaded step) $(near "$(field "$part" guest loaded at)" -547,-601 6)" "${part#left_} yes"
		check "$part: ends the chapter alone" "$(field "$part" guest finished step)" "end_card"
		check "$part: every step once" "$(grep -o -E 'event=step:[a-z_]+ ' "$LOGS/$part.guest.log" | sort | uniq -d | wc -l | tr -d ' ')" "0"
		;;
	fall)
		run_peer fall host --step=tile_yard --until=160
		wait_for fall host session
		run_peer fall guest --until=160
		wait
		check_part fall host guest
		for role in host guest; do
			check "fall: $role wakes at the last Standing Man, whole" \
				"$(count fall "$role" put) $(near "$(field fall "$role" there at)" -547,-601 6) $(field fall "$role" there hp)" "1 yes 100"
			check "fall: $role can walk" "$(near "$(field fall "$role" walked at)" "$(field fall "$role" there at)" 8)" "no"
		done
		if [ "$(count fall host stand_ins)" -gt 0 ]; then
			echo "note  fall: no animals stand in the yard yet; the host let them both fall"
		else
			check "fall: the animals are there again, whole" "$(count fall host whole:3)" "1"
		fi
		;;
	*)
		echo "there is no part '$part'"
		exit 2
		;;
	esac
done

if [ "$FAILURES" -gt 0 ]; then
	echo "$FAILURES check(s) failed; logs kept in $LOGS"
	exit 1
fi
rm -rf "$LOGS"
echo "all checks passed"
