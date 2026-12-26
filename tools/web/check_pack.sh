#!/usr/bin/env bash
# Fails when the game's data in the browser build is larger than it may be.
#
#   tools/web/check_pack.sh build/web/index.pck
#
# Everybody who opens the page downloads all of it before they see anything.
# The limit is what the land was allowed to cost when it was filled: 7 MB on
# top of the 28,179,856 bytes there were before. Raise it only on purpose.
set -euo pipefail

MOST_BYTES=35179856

pack="$1"
bytes="$(stat -c %s "$pack")"
if ((bytes > MOST_BYTES)); then
	{
		echo "$pack has $bytes bytes, $((bytes - MOST_BYTES)) more than the $MOST_BYTES it may have."
		echo "Pictures weigh most: look at .godot/imported/*.ctex for the largest, and at"
		echo "\"Import settings\" in assets/textures/README.md for how to make them smaller."
	} >&2
	exit 1
fi
echo "$pack has $bytes bytes, $((MOST_BYTES - bytes)) fewer than it may have"
