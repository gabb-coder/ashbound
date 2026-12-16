class_name SquadNames
extends RefCounted
## Short names for players ("P1" to "P4"), by their place in the roster. The
## roster is sorted the same way on every peer, so everyone sees the same name
## for the same player.

const NAME_FORMAT: String = "P%d"


## Place of the peer in the roster, counting from zero. A peer that is not
## listed (playing solo, or already gone) gets the first place.
static func slot_of(peer_id: int) -> int:
	return maxi(GameState.get_player_ids().find(peer_id), 0)


static func name_of(peer_id: int) -> String:
	return NAME_FORMAT % (slot_of(peer_id) + 1)
