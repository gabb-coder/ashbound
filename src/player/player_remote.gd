class_name PlayerRemote
extends RefCounted
## Runs a player that another peer controls. It is drawn where that peer's
## updates say, a moment in the past so there is always a newer update to
## blend towards, and its posture, collider, eye height and weapon follow
## the stance those updates carry. The shots it reports are played at the
## moment in that past it fired them, so they leave the figure as it stood.

## Reported shots kept waiting for their moment; any beyond this are dropped.
const MAX_WAITING_SHOTS: int = 32

var movement: RemoteMovement

var _body: Node3D
var _collider: CollisionShape3D
var _head: Node3D
var _weapon: Weapon
var _delay: float
var _snapshots: SnapshotInterpolator = SnapshotInterpolator.new()
var _clock: RemoteClock = RemoteClock.new()
## Shots reported but not yet played, in the order they arrived, with the
## moment on this peer's clock each was fired.
var _waiting_shots: Array[Shot] = []
var _shot_times: Array[float] = []


## `delay` is how far in the past the player is drawn, in seconds.
func _init(
	body: Node3D,
	collider: CollisionShape3D,
	head: Node3D,
	weapon: Weapon,
	settings: PlayerMovementSettings,
	delay: float,
) -> void:
	_body = body
	_collider = collider
	_head = head
	_weapon = weapon
	_delay = delay
	movement = RemoteMovement.new(settings)
	_weapon.follow(movement.state)


## Records an update from the peer that owns this player. `sent_at` is on
## that peer's clock and `arrived_at` on this one's, in seconds;
## `world_position` is canonical.
func push(
	sent_at: float, arrived_at: float, world_position: Vector3, yaw: float, pitch: float,
	flags: int,
) -> void:
	var time: float = _clock.to_local(sent_at, arrived_at)
	_snapshots.push(time, world_position, yaw, pitch, PlayerStateFlags.sanitize(flags))


## Records a shot the peer that owns this player reported. Its fire time is
## on the same clock as that peer's updates; `arrived_at` is this peer's.
func queue_shot(shot: Shot, arrived_at: float) -> void:
	if _waiting_shots.size() >= MAX_WAITING_SHOTS:
		return
	_waiting_shots.append(shot)
	_shot_times.append(_clock.to_local(shot.fire_time, arrived_at))


## Draws the player for the frame at `now` seconds, `delta` after the last.
## Returns false while there is nothing yet to draw it from.
func update(now: float, delta: float) -> bool:
	if not _snapshots.sample(now - _delay):
		return false
	_pose(delta)
	while not _waiting_shots.is_empty() and _shot_times[0] <= now - _delay:
		_shot_times.pop_front()
		_weapon.show_remote_shot(_waiting_shots.pop_front())
	return true


func _pose(delta: float) -> void:
	_body.global_position = WorldOrigin.to_local(_snapshots.position)
	_body.rotation.y = _snapshots.yaw
	_head.rotation.x = _snapshots.pitch

	var flags: int = _snapshots.flags
	movement.update(_snapshots.velocity, flags, delta)
	PlayerLocomotion.fit_collider_to(_collider, movement.stance.get_height())
	_head.position.y = movement.stance.get_eye_height()

	var state: MovementState = movement.state
	var aiming: bool = PlayerStateFlags.is_aiming(flags)
	_weapon.update_handling(aiming, movement.is_weapon_lowered(), state.landing_speed, delta)
	_weapon.show_reloading(PlayerStateFlags.is_reloading(flags))
	state.aim_amount = _weapon.get_aim_amount()
	state.previous_aim_amount = state.aim_amount
