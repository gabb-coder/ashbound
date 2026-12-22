class_name EnetLink
extends RefCounted
## What an ENet connection, which desktop sessions run on, needs set up.

## How ENet measures each connection for its unreliable-packet back-off: the
## measuring interval, and how fast it recovers. These are ENet's own
## defaults; see keep_unreliable_flowing().
const THROTTLE_INTERVAL_MS: int = 5000
const THROTTLE_ACCELERATION: int = 2


## ENet throws away unreliable packets on purpose when a connection's round
## trip turns unsteady, to ease congestion. A stalled frame on either side
## looks the same to it, and then movement updates and shot reports go
## missing on a perfectly good link. This session sends far too little for
## congestion to be the cause, so the back-off is switched off for `peer`'s
## connection to `peer_id`. Does nothing for a peer of another kind.
static func keep_unreliable_flowing(peer: MultiplayerPeer, peer_id: int) -> void:
	var enet: ENetMultiplayerPeer = peer as ENetMultiplayerPeer
	if enet == null:
		return
	var connection: ENetPacketPeer = enet.get_peer(peer_id)
	if connection != null:
		connection.throttle_configure(THROTTLE_INTERVAL_MS, THROTTLE_ACCELERATION, 0)
