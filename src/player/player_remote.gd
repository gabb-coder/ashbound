class_name PlayerRemote
extends RefCounted
## Runs a player that another peer controls. It is drawn where that peer's
## updates say, a moment in the past so there is always a newer update to
## blend towards, and its posture, collider, eye height and weapon follow
## the stance those updates carry. The shots it reports are played at the
## moment in that past it fired them, so they leave the figure as it stood.
##
## Whether the player is down is the host's word, not the updates': see
## `set_condition`. An update far from the one before it, or the first after
## the host respawned a dead player, is drawn as a cut, and the stride starts
## afresh there.

## Reported shots kept waiting for their moment; any beyond this are dropped.
const MAX_WAITING_SHOTS: int = 32

var movement: RemoteMovement
## True while the host says this player is reviving someone: its weapon is
## drawn lowered, as its owner sees it.
var reviving: bool = false
## True while the player's hands are at something in the story, or carry one
## of its lids: the weapon is out of the way then, too.
var hands_full: bool = false

var _body: Node3D
var _collider: CollisionShape3D
## The capsule's radius as authored, m.
var _radius: float
var _head: Node3D
var _weapon: Weapon
var _delay: float
var _snapshots: SnapshotInterpolator = SnapshotInterpolator.new()
var _condition: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
## How long the updates may disagree with the host before its word is drawn, s.
var _condition_wait: float
## Whether the body is drawn down, and for how long the drawn updates and the
## host have disagreed about it, s.
var _shown_down: bool = false
var _disagreed_for: float = 0.0
## Whether any drawn update has shown the body up. One never seen up that is
## drawn down was lying there before this peer saw it, so it does not fall.
var _seen_up: bool = false
## True from the host's word that the player is DEAD until the first update
## that shows it up again, which is where the host respawned it.
var _awaiting_respawn: bool = false
## Whether the weapon was drawn lowered on the last frame.
var _lowered: bool = false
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
	_radius = (collider.shape as CapsuleShape3D).radius
	_head = head
	_weapon = weapon
	_delay = delay
	movement = RemoteMovement.new(settings)
	_weapon.follow(movement.state)
	_snapshots.snap_distance = Combat.motion.settings.player_snap_distance
	_condition_wait = Combat.motion.settings.player_condition_wait


## Takes the condition the host reports for this player. Fed by this
## player's health link (PlayerVitalsLink). Only the host may put the body
## down or let it up, but it is drawn doing so where its own updates, drawn a
## moment in the past, show it: falling where it fell, getting up where it
## got up, and a dead body lying where it fell until the cut to where it
## respawned. If the updates have not followed the host's word within
## `player_condition_wait`, the body is drawn as the host says anyway.
func set_condition(condition: PlayerCondition.Kind) -> void:
	_condition = condition
	if condition == PlayerCondition.Kind.DEAD:
		_awaiting_respawn = true
	elif condition == PlayerCondition.Kind.DOWNED:
		_awaiting_respawn = false


func get_condition() -> PlayerCondition.Kind:
	return _condition


## Records an update from the peer that owns this player. `sent_at` is on
## that peer's clock and `arrived_at` on this one's, in seconds;
## `world_position` is canonical.
func push(
	sent_at: float, arrived_at: float, world_position: Vector3, yaw: float, pitch: float,
	flags: int,
) -> void:
	var time: float = _clock.to_local(sent_at, arrived_at)
	var clean: int = PlayerStateFlags.sanitize(flags)
	var up: bool = PlayerStateFlags.stance_of(clean) != PlayerStance.Kind.DOWNED
	var respawned: bool = _awaiting_respawn and up
	if _snapshots.push(time, world_position, yaw, pitch, clean, respawned) and respawned:
		_awaiting_respawn = false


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
	var drawn_at: float = now - _delay
	if not _snapshots.sample(drawn_at):
		return false
	var jumped: bool = _snapshots.just_snapped(drawn_at)
	if jumped:
		movement.reset_stride()
	_pose(delta)
	if jumped:
		BodyPlacement.settle(_body)
	while not _waiting_shots.is_empty() and _shot_times[0] <= now - _delay:
		_shot_times.pop_front()
		_weapon.show_remote_shot(_waiting_shots.pop_front())
	return true


func _pose(delta: float) -> void:
	_body.global_position = WorldOrigin.to_local(_snapshots.position)
	_body.rotation.y = _snapshots.yaw
	_head.rotation.x = _snapshots.pitch

	var flags: int = _with_posture(_snapshots.flags, delta)
	movement.update(_snapshots.velocity, flags, delta)
	PlayerLocomotion.fit_collider_to(_collider, movement.stance.get_height(), _radius)
	_head.position.y = movement.stance.get_eye_height()

	var state: MovementState = movement.state
	var aiming: bool = PlayerStateFlags.is_aiming(flags)
	# Once the host has put the player down, a weapon already lowered (for a
	# revive, a sprint) stays down while the body is still drawn falling.
	var held_down: bool = _lowered and _condition != PlayerCondition.Kind.ALIVE
	_lowered = movement.is_weapon_lowered() or reviving or hands_full or held_down
	_weapon.update_handling(aiming, _lowered, state.landing_speed, delta)
	_weapon.show_reloading(PlayerStateFlags.is_reloading(flags))
	state.aim_amount = _weapon.get_aim_amount()
	state.previous_aim_amount = state.aim_amount


## `flags` with the posture the body is drawn in, which follows the drawn
## updates where they agree with the host (see `set_condition`). A player
## drawn down cannot aim; one drawn up while its update says DOWNED stands.
func _with_posture(flags: int, delta: float) -> int:
	var stance: PlayerStance.Kind = PlayerStateFlags.stance_of(flags)
	var drawn_down: bool = stance == PlayerStance.Kind.DOWNED
	var host_down: bool = _condition != PlayerCondition.Kind.ALIVE
	var was_down: bool = _shown_down
	_disagreed_for = 0.0 if drawn_down == host_down else _disagreed_for + delta
	if drawn_down == host_down or _disagreed_for >= _condition_wait:
		_shown_down = host_down
	if _shown_down and not was_down and not _seen_up:
		movement.stance.force(PlayerStance.Kind.DOWNED, 1.0)
	_seen_up = _seen_up or not drawn_down
	if _shown_down:
		stance = PlayerStance.Kind.DOWNED
	elif drawn_down:
		stance = PlayerStance.Kind.STAND
	return PlayerStateFlags.pack(
		stance,
		PlayerStateFlags.is_on_floor(flags),
		PlayerStateFlags.is_aiming(flags) and not _shown_down,
		PlayerStateFlags.is_reloading(flags),
		PlayerStateFlags.is_working_loose(flags),
	)
