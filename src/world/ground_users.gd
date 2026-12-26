class_name GroundUsers
extends RefCounted
## Whom this peer keeps solid ground for, by where they are (canonical). The
## host simulates everyone in the session and every monster, dead ones too, so
## it needs ground under them all; a client only under its own player. One
## still on its way to a host keeps it under its solo game's monsters too: they
## stand still for now, and go on if it does not get there.


## Every place this peer keeps ground round, its own player's first. Empty
## while it has no player: a session is starting or ending then.
static func positions(terrain: TerrainSettings) -> PackedVector3Array:
	var ids: Array[int] = [NetManager.local_player_id()]
	if NetManager.is_host():
		ids.append_array(_other_ids())
	var found: PackedVector3Array = []
	for peer_id: int in ids:
		var at: Vector3 = _position_of(peer_id, terrain)
		if at.is_finite():
			found.append(at)
	if not found.is_empty():
		for monster: Monster in Combat.enemies.get_monsters():
			if monster.is_replica:
				continue
			var at: Vector3 = monster.get_world_position()
			if is_in_world(at, terrain):
				found.append(at)
	return found


## Where the others in the session are: this peer flies their rounds too,
## wherever they are.
static func other_positions(terrain: TerrainSettings) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for peer_id: int in _other_ids():
		var at: Vector3 = _position_of(peer_id, terrain)
		if at.is_finite():
			found.append(at)
	return found


## Where this peer's own player is, or INF while it has none.
static func own_position(terrain: TerrainSettings) -> Vector3:
	return _position_of(NetManager.local_player_id(), terrain)


## A position another peer reports may be anything. Nothing is made for one
## no player could reach.
static func is_in_world(world_position: Vector3, terrain: TerrainSettings) -> bool:
	var from_centre: float = Vector2(world_position.x, world_position.z).length()
	return world_position.is_finite() and from_centre <= terrain.rim_end


## Where player `peer_id` is, or INF if that is unknown or outside the world.
static func _position_of(peer_id: int, terrain: TerrainSettings) -> Vector3:
	if not GameState.has_player_position(peer_id):
		return Vector3.INF
	var at: Vector3 = GameState.get_player_position(peer_id)
	return at if is_in_world(at, terrain) else Vector3.INF


## Everyone in the session but this peer's own player. The solo player is not
## on the roster, whoever is in a session is.
static func _other_ids() -> Array[int]:
	return GameState.get_player_ids().filter(
		func(peer_id: int) -> bool: return peer_id != NetManager.local_player_id()
	)
