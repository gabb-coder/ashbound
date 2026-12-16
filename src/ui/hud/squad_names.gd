class_name SquadNames
extends RefCounted
## Short names for players ("P1" to "P4"), by their place in the roster. The
## roster is sorted the same way on every peer, so everyone sees the same name
## for the same player.

const NAME_FORMAT: String = "P%d"
const TAG_YOU: String = "YOU"
const TAG_HOST: String = "HOST"


## Place of the peer in the roster, counting from zero. A peer that is not
## listed (playing solo, or already gone) gets the first place.
static func slot_of(peer_id: int) -> int:
	return maxi(GameState.get_player_ids().find(peer_id), 0)


static func name_of(peer_id: int) -> String:
	return NAME_FORMAT % (slot_of(peer_id) + 1)


## The players to list, in roster order. Playing solo, just this peer.
static func listed_peers() -> Array[int]:
	var peers: Array[int] = GameState.get_player_ids()
	if peers.is_empty():
		peers.append(NetManager.local_peer_id())
	return peers


## The tag shown beside a player's name: this peer, the host, or neither.
static func tag_of(peer_id: int) -> String:
	if peer_id == NetManager.local_peer_id():
		return TAG_YOU
	return TAG_HOST if peer_id == NetManager.HOST_PEER_ID else ""
