class_name NetRole
extends RefCounted
## Whether a node is the host, from its own MultiplayerAPI: for anything
## under /root that is exactly NetManager.is_host(), and it lets a test run a
## client copy under a MultiplayerAPI of its own.


## A node out of the tree has no MultiplayerAPI, and a peer whose link has
## gone is not the host (asking it for its id would log an error).
static func is_host(node: Node) -> bool:
	if not node.is_inside_tree():
		return false
	var api: MultiplayerAPI = node.multiplayer
	var peer: MultiplayerPeer = api.multiplayer_peer
	var live: bool = peer != null and peer.get_connection_status() == peer.CONNECTION_CONNECTED
	return live and api.is_server()
