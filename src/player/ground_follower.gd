class_name GroundFollower
extends RefCounted
## Moves a body one physics step and keeps it in touch with the ground: over
## low ledges going up, and down walkable slopes without skipping off them.
##
## A capsule meets a ledge with the curved part of its base, which the
## physics body treats as a wall. When that happens this lifts the body just
## enough to keep moving, one physics step at a time, so it rolls up over the
## edge. Slopes, real walls and ledges above the step height are left alone.
##
## The engine's own floor snap is not used: pressed against a wall it sweeps
## the body through the ground it is standing on.

## Height gains below this are contact noise, in metres.
const MIN_GAIN: float = 0.005
## How far past the touched edge to look for the top of the step, in metres.
const PROBE_INSET: float = 0.05
## Extra reach when looking for the slope under the body, in metres.
const SNAP_MARGIN: float = 0.01

var settings: PlayerMovementSettings
## True when the body ended its latest move supported by ground.
var grounded: bool = false
## Normal of the ground under the body; straight up when there is none.
var floor_normal: Vector3 = Vector3.UP

## Height gained so far in the climb under way, in metres. One climb can take
## several physics steps; together they may not exceed the step height.
var _climbed: float = 0.0


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings


## Moves `body` by one step of its velocity and updates `grounded`.
func move(body: CharacterBody3D, delta: float) -> void:
	var was_grounded: bool = grounded
	if was_grounded and _step_up(body, delta):
		grounded = true
		floor_normal = Vector3.UP
		return
	var pressing: bool = was_grounded and body.velocity.y <= 0.0
	if pressing:
		# One step of gravity into the ground, so the move itself touches it
		# and the body knows it is standing on something.
		body.velocity.y = -settings.gravity * delta
	body.move_and_slide()
	if body.is_on_floor():
		grounded = true
		floor_normal = body.get_floor_normal()
		_climbed = 0.0
	else:
		grounded = pressing and _snap_down(body, delta)
		if not grounded:
			floor_normal = Vector3.UP
	if grounded and pressing:
		body.velocity.y = 0.0


## Forgets the ground, for a body that was just placed somewhere else.
func reset() -> void:
	grounded = false
	floor_normal = Vector3.UP
	_climbed = 0.0


## Moves the body up onto a low ledge, if a ledge is what blocks it. Returns
## false when the body was not moved and should move normally.
func _step_up(body: CharacterBody3D, delta: float) -> bool:
	var motion: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z) * delta
	var lift: float = settings.max_step_height - _climbed
	if motion.is_zero_approx() or body.velocity.y > 0.0 or lift < MIN_GAIN:
		return false
	var start: Transform3D = body.global_transform
	var blocked: KinematicCollision3D = KinematicCollision3D.new()
	if not body.test_move(start, motion, blocked):
		return false
	if _is_walkable(blocked.get_normal()):
		return false
	if not _has_step_top(body, blocked.get_position(), motion.normalized(), lift):
		return false

	var overhead: KinematicCollision3D = KinematicCollision3D.new()
	if body.test_move(start, Vector3.UP * lift, overhead):
		lift = overhead.get_travel().y
	var raised: Transform3D = start.translated(Vector3.UP * lift)
	var forward: Vector3 = motion
	var ahead: KinematicCollision3D = KinematicCollision3D.new()
	if body.test_move(raised, motion, ahead):
		forward = ahead.get_travel()
	if forward.is_zero_approx():
		return false

	var moved: Transform3D = raised.translated(forward)
	var settle: KinematicCollision3D = KinematicCollision3D.new()
	if not body.test_move(moved, Vector3.DOWN * lift, settle):
		return false
	var gain: float = lift + settle.get_travel().y
	if gain < MIN_GAIN:
		return false
	body.global_position = moved.origin + settle.get_travel()
	_climbed += gain
	return true


## True when ground the body can stand on lies just past `contact`, no more
## than `reach` metres above the body's feet.
func _has_step_top(
	body: CharacterBody3D, contact: Vector3, direction: Vector3, reach: float
) -> bool:
	var feet: float = body.global_position.y
	var from: Vector3 = contact + direction * PROBE_INSET
	from.y = feet + reach + PROBE_INSET
	var to: Vector3 = Vector3(from.x, feet + MIN_GAIN, from.z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, to, PhysicsLayers.WORLD
	)
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var normal: Vector3 = hit["normal"]
	return _is_walkable(normal)


## Puts the body back on a walkable slope it has just moved off the top of.
## Reaches only as far as the steepest walkable slope could have dropped away
## in this step, so real ledges are still fallen off.
func _snap_down(body: CharacterBody3D, delta: float) -> bool:
	var travelled: float = Vector2(body.velocity.x, body.velocity.z).length() * delta
	var steepest: float = tan(deg_to_rad(settings.max_floor_angle_degrees))
	var reach: float = travelled * steepest + SNAP_MARGIN
	var below: KinematicCollision3D = KinematicCollision3D.new()
	if not body.test_move(body.global_transform, Vector3.DOWN * reach, below):
		return false
	if not _is_walkable(below.get_normal()):
		return false
	body.global_position.y += below.get_travel().y
	floor_normal = below.get_normal()
	return true


func _is_walkable(normal: Vector3) -> bool:
	return normal.y >= settings.get_min_floor_normal_y()
