class_name CameraRig
extends Node3D
## The first-person eye. It sits at the body's eye position, drawn smoothly
## between physics steps, and layers the camera's cosmetic motion on top:
## stride bob, landing dip, lean, shake and field of view.
##
## Every layer is driven by what the body did (MovementState), never by a
## clock of its own. The layers move only the Camera3D below this node; this
## node's own position and rotation are the true eye, which shots use.
## A blow to the player (add_hurt) also rolls and pushes the Camera3D for a
## moment, through its own springs, without turning the view; that too is
## cosmetic.

@export var settings: CameraRigSettings
## How much the view magnifies when fully aimed. Set from the held weapon.
var aim_zoom: float = 1.0

var _state: MovementState
var _previous_eye: Vector3 = Vector3.ZERO
var _current_eye: Vector3 = Vector3.ZERO
var _last_body: Vector3 = Vector3.ZERO
var _has_eye: bool = false
var _was_on_floor: bool = false
## Height the eye has yet to catch up after the ground rose or fell under
## the body, in metres. Negative while the eye is still below.
var _step_offset: float = 0.0
var _landing: DampedSpring
var _bob_weight: float = 0.0
var _lean: float = 0.0
var _sprint_fov: float = 0.0
var _shake: CameraShake
var _hurt: HurtCameraLayer = HurtCameraLayer.new()

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_landing = DampedSpring.new(settings.landing_frequency)
	_shake = CameraShake.new(settings.shake_frequency, settings.shake_decay)
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)
	EventBus.surface_struck.connect(_on_surface_struck)
	set_process(false)


## Starts driving the camera from `state`. Only the local player's rig runs.
func activate(state: MovementState) -> void:
	_state = state
	_camera.fov = settings.base_fov
	set_process(true)


## Records where the eye is after a physics step. `body_position` is the
## body's feet, in local space.
func physics_update(body_position: Vector3, eye_height: float, delta: float) -> void:
	var moved: Vector3 = body_position - _last_body
	var jumped: bool = not _has_eye or moved.length() > settings.teleport_distance
	if jumped:
		_step_offset = 0.0
	else:
		_step_offset *= exp(-settings.ground_follow_rate * delta)
		if _state.on_floor and _was_on_floor:
			var limit: float = settings.ground_follow_limit
			_step_offset = clampf(_step_offset - moved.y, -limit, limit)
	var eye: Vector3 = body_position + Vector3.UP * (eye_height + _step_offset)
	_previous_eye = eye if jumped else _current_eye
	_current_eye = eye
	_last_body = body_position
	_has_eye = true
	_was_on_floor = _state.on_floor
	if _state.landing_speed > 0.0:
		var speed: float = minf(_state.landing_speed, settings.landing_speed_cap)
		_landing.push(-speed * settings.landing_push_per_speed)


## Jolts the camera, by a share of a full shake (0 to 1). Cosmetic.
func add_shake(jolt: float) -> void:
	_shake.add(jolt)


## Knocks the camera back from a blow of `strength` 0 to 1 (how hard it
## lands: PlayerHealthSettings.hurt_share). `source_direction` is from where
## the blow came toward the eye, in camera space. Cosmetic; only the local
## player's rig runs, so any other is left alone.
func add_hurt(strength: float, source_direction: Vector3) -> void:
	if is_processing():
		_hurt.kick(strength, source_direction, settings)


## Where the camera is drawn relative to the true eye, in metres.
func get_cosmetic_offset() -> Vector3:
	return _camera.position


func _process(delta: float) -> void:
	if not _has_eye:
		return
	var fraction: float = Engine.get_physics_interpolation_fraction()
	global_position = _previous_eye.lerp(_current_eye, fraction)

	var motion: float = settings.camera_motion
	var aim: float = _state.aim_amount_at(fraction)
	var bob: Vector3 = _bob(fraction, aim, delta)
	var sideways: float = _state.velocity.dot(global_basis.x)
	var lean_target: float = -sideways * deg_to_rad(settings.strafe_roll_per_speed)
	_lean = lerpf(_lean, lean_target, _blend(settings.strafe_roll_rate, delta))
	var dip: float = _landing.step(delta)
	var shake: Vector3 = _shake.step(delta)
	var thrown: Vector3 = Vector3(shake.x, shake.y, 0.0) * settings.shake_offset
	var rolled: float = shake.z * deg_to_rad(settings.shake_roll_degrees)
	_hurt.step(delta, settings)
	_camera.position = (Vector3(bob.x, bob.y + dip, 0.0) + thrown + _hurt.offset) * motion
	_camera.rotation.z = (bob.z + _lean + rolled + _hurt.roll) * motion

	var sprint_target: float = _state.sprint_share * settings.sprint_fov
	_sprint_fov = lerpf(_sprint_fov, sprint_target, _blend(settings.fov_rate, delta))
	var wide: float = deg_to_rad(settings.base_fov + _sprint_fov * motion)
	var zoom: float = lerpf(1.0, aim_zoom, aim)
	_camera.fov = rad_to_deg(2.0 * atan(tan(wide / 2.0) / zoom))


## Stride bob for this frame: x and y are metres, z is roll in radians.
func _bob(fraction: float, aim: float, delta: float) -> Vector3:
	var striding: bool = (
		_state.on_floor
		and _state.stance != PlayerStance.Kind.SLIDE
		and _state.stance != PlayerStance.Kind.VAULT
	)
	_bob_weight = lerpf(
		_bob_weight, 1.0 if striding else 0.0, _blend(settings.bob_blend_rate, delta)
	)
	var strength: float = (
		_state.get_horizontal_speed() * _bob_weight * lerpf(1.0, settings.bob_aim_scale, aim)
	)
	var phase: float = _state.stride_phase_at(fraction)
	var side: float = StrideBob.lateral(phase)
	return Vector3(
		side * settings.bob_side_per_speed * strength,
		StrideBob.vertical(phase) * settings.bob_height_per_speed * strength,
		-side * deg_to_rad(settings.bob_roll_per_speed) * strength,
	)


## Frame-rate independent blend factor for easing toward a target.
func _blend(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## A round striking close to the eye rattles the camera, harder the closer.
func _on_surface_struck(world_position: Vector3, _surface_id: StringName, _speed: float) -> void:
	if not is_processing():
		return
	var distance: float = WorldOrigin.to_local(world_position).distance_to(global_position)
	var nearness: float = 1.0 - distance / settings.impact_shake_range
	if nearness > 0.0:
		_shake.add(settings.impact_shake * nearness)


func _on_world_origin_shifted(shift: Vector3) -> void:
	_previous_eye -= shift
	_current_eye -= shift
	_last_body -= shift
