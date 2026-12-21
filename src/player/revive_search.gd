class_name ReviveSearch
extends RefCounted
## Finds the downed teammate a player could revive from where it stands, for
## that player's PlayerVitalsLink on its own peer, and builds the trigger
## area a player carries for others' searches to find while it is DOWNED.
## A teammate someone else is reviving, as the host last said, is not
## offered: a player holding interact on them is offered them, and asks,
## once that revive ends.
##
## On the physics tick the floating origin moves, the physics server still
## has every area where it was before the move, so that tick keeps the last
## answer instead of losing the teammate for a tick (and with it a revive
## under way). Holds only the player it searches for.

## Name of the trigger area under the Player.
const TRIGGER_NAME: StringName = &"ReviveTrigger"
## Height of the trigger's centre above the player's feet, m. The search
## point is as high above the reviver's feet, so the trigger's radius
## (revive_range) is the reach feet to feet, as the host measures it.
const TRIGGER_HEIGHT: float = 0.4
## Most areas one search looks at: teammates' triggers and a few more.
const MAX_HITS: int = 16

var _player: Player
var _query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
## The last answer, and the physics tick the origin last moved on.
var _found: int = 0
var _origin_moved_on: int = -1


func _init(player: Player) -> void:
	_player = player
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	_query.collision_mask = PhysicsLayers.INTERACTABLE
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)


## The trigger area for a player: a sphere of `radius` m at TRIGGER_HEIGHT,
## on no layer until its owner puts it on one, never monitoring.
static func make_trigger(radius: float) -> Area3D:
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = radius
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = sphere
	var area: Area3D = Area3D.new()
	area.name = TRIGGER_NAME
	area.position = Vector3.UP * TRIGGER_HEIGHT
	area.monitoring = false
	area.collision_mask = 0
	area.collision_layer = 0
	area.add_child(shape)
	return area


## The player that owns `collider` if it is a revive trigger, else null.
static func trigger_owner(collider: Object) -> Player:
	var area: Area3D = collider as Area3D
	if area == null or area.name != TRIGGER_NAME:
		return null
	return area.get_parent() as Player


## The peer id of the nearest other player whose trigger holds the point
## TRIGGER_HEIGHT above this player's feet and whom nobody else is reviving,
## or 0.
func find() -> int:
	if _origin_moved_on == Engine.get_physics_frames():
		return _found
	_query.position = _player.global_position + Vector3.UP * TRIGGER_HEIGHT
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var own_id: int = _player.get_multiplayer_authority()
	var nearest_distance: float = INF
	_found = 0
	for hit: Dictionary in space.intersect_point(_query, MAX_HITS):
		var other: Player = trigger_owner(hit.get("collider"))
		if other == null or other == _player or _revived_by_another(other, own_id):
			continue
		var distance: float = other.global_position.distance_squared_to(_player.global_position)
		if distance < nearest_distance:
			_found = other.get_multiplayer_authority()
			nearest_distance = distance
	return _found


func _revived_by_another(other: Player, own_id: int) -> bool:
	var vitals: PlayerVitals = Combat.player_health.get_vitals(other.get_multiplayer_authority())
	return vitals != null and vitals.is_being_revived() and vitals.reviver_peer_id != own_id


func _on_world_origin_shifted(_shift: Vector3) -> void:
	_origin_moved_on = Engine.get_physics_frames()
