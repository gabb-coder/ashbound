class_name PlayerLocomotion
extends RefCounted
## Runs one player's body for a physics step: reads the player's intent, asks
## the motor for a velocity, moves the body along the ground and fits the
## collider to the stance.

var motor: PlayerMotor
## How far the weapon is raised to the eye, 0 to 1. Set by the owner.
var aim_amount: float = 0.0
## True while something else the player is doing rules out sprinting.
var sprint_blocked: bool = false
## Share of the usual target speed, 0 to 1. Set by the owner while the body
## flinches from a hit; the motor still accelerates toward the lower target.
var speed_scale: float = 1.0
## True while the player carries something heavy in both hands: no running,
## jumping or climbing, and no more than a walk. Set by the owner.
var is_carrying: bool = false

var _body: CharacterBody3D
var _collider: CollisionShape3D
## The capsule's radius as authored, m: a posture lower than its width
## narrows it only while it lasts.
var _radius: float
var _input: PlayerInput
var _settings: PlayerMovementSettings
var _motor_input: MotorInput = MotorInput.new()
var _ground: GroundFollower
var _vault_probe: VaultProbe


func _init(
	body: CharacterBody3D,
	collider: CollisionShape3D,
	input: PlayerInput,
	settings: PlayerMovementSettings,
) -> void:
	_body = body
	_collider = collider
	_radius = (collider.shape as CapsuleShape3D).radius
	_input = input
	_settings = settings
	motor = PlayerMotor.new(settings)
	_ground = GroundFollower.new(settings)
	_vault_probe = VaultProbe.new(settings)


## Advances the body by one physics step.
func tick(delta: float) -> void:
	_read_input()
	_body.velocity = motor.step(_body.velocity, _motor_input, delta)
	_ground.move(_body, _collider.shape, delta)
	motor.state.eased = _ground.wedge.hold.eased
	fit_collider()


## True when something holds the body up. Unlike the body's own floor check,
## this also holds while it steps over a ledge, follows a slope down or
## slides down a face too steep to stand on.
func is_grounded() -> bool:
	return _ground.grounded or _ground.is_on_steep()


## What the body did on the latest physics step.
func get_state() -> MovementState:
	return motor.state


## Eye height above the feet in metres, for the current posture.
func get_eye_height() -> float:
	return motor.stance.get_eye_height()


## Puts the body down on the ground (the host's verdict), or lets it get up.
func set_downed(downed: bool) -> void:
	motor.stance.set_downed(downed)


## Places the body at `local_position` (feet, local space) at rest. For
## Player.place: one of the few direct position writes. The ground under the
## old place is forgotten, so the next step finds the ground under the new
## one, and whatever the body was in the middle of there ends.
func teleport(local_position: Vector3) -> void:
	_body.global_position = local_position
	BodyPlacement.settle(_body)
	_body.velocity = Vector3.ZERO
	_ground.reset()
	motor.reset()


## Fits the collider to the current posture. The feet stay where they are.
func fit_collider() -> void:
	fit_collider_to(_collider, motor.stance.get_height(), _radius)


## Makes `collider`'s capsule `height` metres tall, standing on the feet, and
## `radius` metres wide, or as wide as so low a capsule can be (half its
## height). The engine narrows a capsule set lower than its width and never
## widens it again, so the radius is set every time.
static func fit_collider_to(collider: CollisionShape3D, height: float, radius: float) -> void:
	var capsule: CapsuleShape3D = collider.shape
	capsule.height = height
	capsule.radius = minf(radius, height / 2.0)
	collider.position.y = height / 2.0


func _read_input() -> void:
	var move: Vector2 = _input.get_move_vector()
	_motor_input.wish_direction = _body.global_basis * Vector3(move.x, 0.0, move.y)
	_motor_input.facing = -_body.global_basis.z
	_motor_input.wants_sprint = (
		_input.wants_sprint() and not sprint_blocked and not is_carrying
	)
	_motor_input.wants_crouch = _input.wants_crouch()
	_motor_input.aim_amount = aim_amount
	_motor_input.speed_scale = speed_scale
	_motor_input.is_carrying = is_carrying
	_motor_input.on_floor = _ground.grounded
	_motor_input.floor_normal = _ground.floor_normal
	_motor_input.steep_normal = _ground.steep_normal
	_motor_input.is_wedged = _ground.wedge.hold.is_held
	_motor_input.caught_speed = _ground.wedge.hold.caught_speed
	_motor_input.can_stand = _can_stand()
	_motor_input.jump_pressed = (
		_input.is_jump_just_pressed() and not is_carrying and not _try_vault()
	)


## False when something overhead leaves no room for the standing collider.
func _can_stand() -> bool:
	var headroom: float = _settings.stand_height - motor.stance.get_height()
	if headroom <= 0.0:
		return true
	return not _body.test_move(_body.global_transform, Vector3.UP * headroom)


## A jump pressed while moving at a ledge climbs it instead. Returns true
## when a vault started.
func _try_vault() -> bool:
	if motor.is_vaulting() or motor.stance.is_low():
		return false
	if _motor_input.get_forward_share() < _settings.sprint_min_forward_share:
		return false
	var capsule: CapsuleShape3D = _collider.shape
	var height: float = _vault_probe.find_ledge(_body, _motor_input.facing, capsule)
	if height == VaultProbe.NONE:
		return false
	motor.begin_vault(height, _motor_input.facing)
	return true
