extends RefCounted
## For world_smoke.gd: moves this peer's own player as no body could, once a
## physics tick, until it finds itself somewhere it did not put it: the host
## has sent it back.
##
## Kinds: speed (runs half as fast again on top of what the keys do), teleport
## (one leap to the side), fly (rises off the ground and stays up), under
## (sinks through the ground, which it no longer meets).

## Added to the runner's own speed, m/s.
const EXTRA_SPEED: float = 5.0
const LEAP: float = 40.0
const RISE_SPEED: float = 3.0
const FLYING_HEIGHT: float = 8.0
const SINK_SPEED: float = 3.0
## Less than what makes the player's own peer lift it out (GroundGuard), m.
const DEPTH: float = 1.5
## Further than the player gets by itself in a tick, m.
const PUT_BACK_DISTANCE: float = 0.4

var was_put_back: bool = false

var _kind: String
var _player: Player
var _way: Vector2
var _cheats_for: float = 0.0
var _left_at: Vector3
var _collision_mask: int


func _init(kind: String, player: Player, way: Vector2) -> void:
	_kind = kind
	_player = player
	_way = way
	_left_at = player.get_world_position()
	_collision_mask = player.collision_mask
	if kind == "under":
		player.collision_mask = 0


func step(delta: float) -> void:
	var at: Vector3 = _player.get_world_position()
	was_put_back = was_put_back or at.distance_to(_left_at) > PUT_BACK_DISTANCE
	if was_put_back:
		_player.collision_mask = _collision_mask
		return
	var is_first: bool = _cheats_for == 0.0
	_cheats_for += delta
	match _kind:
		"speed":
			at += Vector3(_way.x, 0.0, _way.y) * EXTRA_SPEED * delta
			at.y = _ground(at)
		"teleport":
			if is_first:
				at += Vector3(_way.y, 0.0, -_way.x) * LEAP
				at.y = _ground(at)
		"fly":
			at.y = _ground(at) + minf(RISE_SPEED * _cheats_for, FLYING_HEIGHT)
		"under":
			at.y = _ground(at) - minf(SINK_SPEED * _cheats_for, DEPTH)
	_player.velocity.y = 0.0
	_player.global_position = WorldOrigin.to_local(at)
	_left_at = at


func _ground(at: Vector3) -> float:
	return ChunkManager.active.ground_height(at)
