class_name ReplicatedMotion
extends Node
## Puts a host-driven mover on every peer's screen. A child of the mover's
## root Node3D, beside the Damageable that `damageable` points at, which must
## come before this node so its target_id is set when this node registers.
##
## On the host the root is driven by its owner and read for snapshots
## (capture). On a client MotionStream pushes the snapshots here and, each
## physics tick before rounds fly, poses the root at its view time; posed
## then lets the owner pose anything else (hitboxes) in the same tick. Until
## it can be drawn (the clock is synced, the view delay is trusted and a
## snapshot has come) a client's mover is hidden and its hitboxes let rounds
## through. Snapshots carry the root canonical, so nothing here depends on
## this peer's origin.

## The root was just drawn at `view_time` (the host moment, session clock, s).
signal posed(view_time: float)

## Keys of the Dictionary sample_at returns.
const POSITION: StringName = &"position"
const YAW: StringName = &"yaw"
const AUX: StringName = &"aux"
const VELOCITY: StringName = &"velocity"

@export var damageable: Damageable
## Host: returns one more float to send with each snapshot (a monster's head
## yaw); unset, 0.0 is sent.
var aux_source: Callable
## The stream and tick stamps this mover uses. Left null, Combat's are taken
## when it enters the tree; a test running a client copy sets its own first.
var stream: MotionStream
var lag_compensation: LagCompensation

var _interpolator: SnapshotInterpolator
## The id this mover registered under, kept so it unregisters under the same.
var _id: int = 0
var _aux: float = 0.0
var _shown: bool = true


func _enter_tree() -> void:
	if stream == null:
		stream = Combat.motion
	if lag_compensation == null:
		lag_compensation = Combat.lag_compensation
	if _interpolator == null:
		_interpolator = _new_interpolator()
	_id = damageable.target_id
	stream.register(self)
	lag_compensation.register_mover(self)


func _exit_tree() -> void:
	stream.unregister(self)
	lag_compensation.unregister_mover(self)


func _ready() -> void:
	EventBus.session_started.connect(reset)
	EventBus.session_ended.connect(reset.unbind(1))
	_shown = multiplayer.is_server()
	# Hitboxes switch themselves on when ready; this settles after them.
	_reapply.call_deferred()


## The id snapshots carry for this mover: its target's id, as it was when
## the mover entered the tree.
func mover_id() -> int:
	return _id


## The root's canonical position.
func get_world_position() -> Vector3:
	return WorldOrigin.to_world(_root().global_position)


## Host: what a snapshot carries for this mover: [canonical root position,
## yaw in radians, aux].
func capture() -> Array:
	return [get_world_position(), _root().global_rotation.y, get_aux()]


## Client: one snapshot, stamped `sent_at` (the host's tick stamp, session
## clock, s), with the root at `world_position` (canonical) turned to `yaw`.
func push(sent_at: float, world_position: Vector3, yaw: float, aux: float) -> void:
	if is_finite(sent_at) and world_position.is_finite() and is_finite(yaw) and is_finite(aux):
		_interpolator.push(sent_at, world_position, yaw, aux)


## Client: draws the root where the host had it at `view_time` and shows the
## mover. Stays hidden while no snapshot has come.
func pose(view_time: float) -> void:
	if not _interpolator.sample(view_time):
		conceal()
		return
	var root: Node3D = _root()
	root.global_position = WorldOrigin.to_local(_interpolator.position)
	var turn: Vector3 = root.global_rotation
	turn.y = _interpolator.yaw
	root.global_rotation = turn
	_aux = _interpolator.pitch
	_show(true)
	posed.emit(view_time)


## Client: hides the mover and lets rounds through it.
func conceal() -> void:
	_show(false, true)


## Client: where the host had this mover at `view_time`, as {position
## (canonical), yaw, aux, velocity (m/s)}, for figures drawn between ticks.
## Empty while no snapshot has come.
func sample_at(view_time: float) -> Dictionary:
	if not _interpolator.sample(view_time):
		return {}
	return {
		POSITION: _interpolator.position, YAW: _interpolator.yaw,
		AUX: _interpolator.pitch, VELOCITY: _interpolator.velocity,
	}


## The host's aux_source on the host; the drawn value on a client.
func get_aux() -> float:
	if multiplayer.is_server():
		return float(aux_source.call()) if aux_source.is_valid() else 0.0
	return _aux


## Forgets every snapshot, as when a session starts or ends. The mover shows
## at once where this peer drives it, and hides until drawn where it does not.
## One already out of the tree, waiting to be freed, has nothing to forget.
func reset() -> void:
	if not is_inside_tree():
		return
	_interpolator = _new_interpolator()
	_aux = 0.0
	_show(multiplayer.is_server(), true)


func _root() -> Node3D:
	return get_parent() as Node3D


func _new_interpolator() -> SnapshotInterpolator:
	var interpolator: SnapshotInterpolator = SnapshotInterpolator.new()
	interpolator.snap_distance = stream.settings.mover_snap_distance
	interpolator.max_extrapolation = stream.settings.max_extrapolation
	return interpolator


func _reapply() -> void:
	_show(_shown, true)


## Shows or hides the mover. Hitboxes follow, and stay off while it is down.
func _show(shown: bool, force: bool = false) -> void:
	if shown == _shown and not force:
		return
	_shown = shown
	_root().visible = shown
	for hitbox: Hitbox in damageable.get_all_hitboxes():
		hitbox.set_enabled(shown and damageable.is_alive())
