class_name PlayerMotor
extends RefCounted
## Turns movement intent into a velocity, one physics step at a time. Speed
## is always built up or shed at a rate, never set: starting, stopping,
## turning and reversing each have their own.
##
## Holds no reference to the scene, so the same code can run for the local
## player now and for prediction or host-side checks later.

var settings: PlayerMovementSettings
var stance: PlayerStance
## What the body did on the latest step, for the camera, sounds and network.
var state: MovementState = MovementState.new()

var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _was_on_floor: bool = true
var _was_on_steep: bool = false
## Velocity this motor last asked for. What the body reports has already lost
## what a landing took from it.
var _asked: Vector3 = Vector3.ZERO
## The climb over a ledge under way, if any.
var _vault: VaultMove


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings
	stance = PlayerStance.new(movement_settings)


## Returns the velocity for this step. `velocity` is what the body had after
## its last move.
func step(velocity: Vector3, input: MotorInput, delta: float) -> Vector3:
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var landing_speed: float = _take_landing_speed(input)
	stance.update(input, horizontal.length(), delta)
	if _vault != null:
		return _step_vault(velocity, input, delta)

	var kept: float = 1.0 - settings.get_landing_loss(landing_speed)
	var jumps: bool = _takes_jump(input, delta)
	if input.is_on_steep() and not jumps:
		var sliding: Vector3 = SteepSlide.step(velocity, input, settings, delta) * kept
		_record(sliding, input, landing_speed, delta)
		return sliding

	if stance.kind == PlayerStance.Kind.SLIDE and input.on_floor:
		horizontal = _step_slide(horizontal, input, delta)
	elif input.on_floor:
		horizontal = _step_ground(horizontal, input, delta)
	else:
		horizontal = _step_air(horizontal, input, delta)
	horizontal *= kept

	var vertical: float = 0.0 if input.on_floor else velocity.y - settings.gravity * delta
	if jumps:
		vertical = settings.get_jump_speed()
	var result: Vector3 = Vector3(horizontal.x, vertical, horizontal.z)
	_record(result, input, landing_speed, delta)
	return result


## Starts a climb onto a ledge `ledge_height` metres above the feet, in the
## horizontal unit `direction`. Movement input is ignored until it ends.
func begin_vault(ledge_height: float, direction: Vector3) -> void:
	_vault = VaultMove.new(settings, ledge_height, direction)
	stance.begin_vault()
	_coyote_left = 0.0
	_jump_buffer_left = 0.0


## Drops whatever the body was in the middle of (a vault, a slide, a fall),
## for a body that was just placed somewhere else, at rest.
func reset() -> void:
	_vault = null
	stance.interrupt()
	_coyote_left = 0.0
	_jump_buffer_left = 0.0
	_was_on_floor = true
	_was_on_steep = false
	_asked = Vector3.ZERO


func is_vaulting() -> bool:
	return _vault != null


## Speed in m/s the body is trying to reach with this input, before the
## input's own strength scales it. A downed body crawls; getting up, the
## crawl gives way to the usual pace as the body rises.
func get_target_speed(input: MotorInput) -> float:
	var speed: float = settings.walk_speed
	if stance.kind == PlayerStance.Kind.SPRINT:
		speed = settings.sprint_speed
	if input.is_carrying:
		speed = minf(speed, settings.carry_speed)
	speed = lerpf(speed, settings.crouch_speed, stance.get_crouch_amount())
	if stance.kind == PlayerStance.Kind.DOWNED:
		speed = settings.crawl_speed
	else:
		speed = lerpf(speed, settings.crawl_speed, stance.get_downed_amount())

	var forward: float = input.get_forward_share()
	var straight_scale: float = 1.0 if forward >= 0.0 else settings.backward_speed_scale
	speed *= lerpf(settings.strafe_speed_scale, straight_scale, absf(forward))
	speed *= lerpf(1.0, settings.aim_speed_scale, input.aim_amount)
	return speed * clampf(input.speed_scale, 0.0, 1.0) * _slope_scale(input)


## Slower uphill, a little faster downhill.
func _slope_scale(input: MotorInput) -> float:
	if not input.on_floor or input.wish_direction.is_zero_approx():
		return 1.0
	var climb: float = -input.wish_direction.normalized().dot(input.floor_normal)
	if climb > 0.0:
		return maxf(1.0 - settings.uphill_penalty * climb, 0.0)
	return 1.0 - settings.downhill_bonus * climb


func _step_vault(velocity: Vector3, input: MotorInput, delta: float) -> Vector3:
	var result: Vector3 = _vault.step(velocity, delta)
	if _vault.is_done():
		_vault = null
		stance.end_vault()
	_was_on_floor = false
	_was_on_steep = false
	_record(result, input, 0.0, delta)
	state.on_floor = false
	return result


func _step_ground(horizontal: Vector3, input: MotorInput, delta: float) -> Vector3:
	var wish: Vector3 = input.wish_direction.limit_length(1.0)
	if wish.is_zero_approx():
		return horizontal.move_toward(Vector3.ZERO, settings.braking * delta)

	var direction: Vector3 = wish.normalized()
	var target: float = get_target_speed(input) * wish.length()
	var along: float = horizontal.dot(direction)
	var sideways: Vector3 = horizontal - direction * along
	sideways = sideways.move_toward(Vector3.ZERO, settings.turn_grip * delta)
	if along < 0.0:
		# Still travelling the other way: come to a stop before pushing off.
		along = minf(along + settings.braking * delta, 0.0)
	elif along < target:
		along = minf(along + _acceleration_at(along, target) * delta, target)
	else:
		along = maxf(along - settings.braking * delta, target)
	return direction * along + sideways


## Strong from a standstill, easing off as walking pace nears, then the
## slower build to a sprint.
func _acceleration_at(speed: float, target: float) -> float:
	if speed >= settings.walk_speed:
		return settings.sprint_acceleration
	var reference: float = maxf(minf(target, settings.walk_speed), 0.001)
	var share: float = clampf(speed / reference, 0.0, 1.0)
	return lerpf(settings.acceleration, settings.acceleration_at_speed, share)


## Sliding keeps its momentum: the ground takes speed away, a downhill adds
## some back, and the player can only lean it sideways.
func _step_slide(horizontal: Vector3, input: MotorInput, delta: float) -> Vector3:
	var speed: float = horizontal.length()
	if is_zero_approx(speed):
		return Vector3.ZERO
	var direction: Vector3 = horizontal / speed
	var downhill: float = direction.dot(input.floor_normal)
	speed += (settings.gravity * downhill - settings.slide_friction) * delta
	var wish: Vector3 = input.wish_direction.limit_length(1.0)
	var lean: Vector3 = wish - direction * wish.dot(direction)
	var steered: Vector3 = direction * speed + lean * settings.slide_steer * delta
	return steered.normalized() * maxf(speed, 0.0)


func _step_air(horizontal: Vector3, input: MotorInput, delta: float) -> Vector3:
	var result: Vector3 = horizontal * exp(-settings.air_drag * delta)
	var wish: Vector3 = input.wish_direction.limit_length(1.0)
	if wish.is_zero_approx():
		return result
	var direction: Vector3 = wish.normalized()
	var room: float = settings.air_steer_speed * wish.length() - result.dot(direction)
	if room > 0.0:
		result += direction * minf(settings.air_acceleration * delta, room)
	return result


## Whether the body jumps on this step. Only a floor can be jumped from,
## never a face it slides down.
func _takes_jump(input: MotorInput, delta: float) -> bool:
	_coyote_left = settings.coyote_time if input.on_floor else maxf(_coyote_left - delta, 0.0)
	if input.jump_pressed:
		_jump_buffer_left = settings.jump_buffer_time
	else:
		_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)

	var has_footing: bool = input.on_floor or _coyote_left > 0.0
	# A jump pressed just before going down must not fire from the buffer.
	var can_jump: bool = input.can_stand and stance.kind != PlayerStance.Kind.DOWNED
	if _jump_buffer_left > 0.0 and has_footing and can_jump and not input.is_carrying:
		_coyote_left = 0.0
		_jump_buffer_left = 0.0
		return true
	return false


## How hard the body met what it is on, in m/s, if it did on this step, else
## 0. Coming down onto a floor that is its downward speed; onto a face, or
## from a face onto a floor, only what goes into the new ground, since the
## rest is carried on along it.
func _take_landing_speed(input: MotorInput) -> float:
	var speed: float = 0.0
	if input.on_floor and _was_on_steep:
		speed = -_asked.dot(input.floor_normal)
	elif input.on_floor and not _was_on_floor:
		speed = -_asked.y
	elif input.is_on_steep() and not _was_on_steep and not _was_on_floor:
		speed = -_asked.dot(input.steep_normal)
	if input.is_wedged:
		# It has asked to fall ever since it was stopped, and has not.
		speed = minf(speed, input.caught_speed)
	_was_on_floor = input.on_floor
	_was_on_steep = input.is_on_steep()
	return maxf(speed, 0.0)


func _record(velocity: Vector3, input: MotorInput, landing_speed: float, delta: float) -> void:
	_asked = velocity
	state.velocity = velocity
	state.on_floor = input.is_supported()
	state.stance = stance.kind
	state.advance_slide(delta)
	state.crouch_amount = stance.get_crouch_amount()
	state.downed_amount = stance.get_downed_amount()
	state.previous_aim_amount = state.aim_amount
	state.aim_amount = input.aim_amount
	state.sprint_share = clampf(
		inverse_lerp(settings.walk_speed, settings.sprint_speed, state.get_horizontal_speed()),
		0.0,
		1.0,
	)
	state.landing_speed = landing_speed
	var carried: bool = (
		stance.kind == PlayerStance.Kind.SLIDE or stance.kind == PlayerStance.Kind.VAULT
		or state.eased > 0.0
	)
	if state.on_floor and not carried:
		var speed: float = state.get_horizontal_speed()
		state.advance_stride(speed * delta, speed, settings)
	else:
		state.hold_stride()
