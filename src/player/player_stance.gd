class_name PlayerStance
extends RefCounted
## Which posture the body is in, and how far through a change of posture it
## is. Collider height, eye height and speed all follow from this one state,
## so they change together.
##
## Holds no reference to the scene.

enum Kind { STAND, CROUCH, SPRINT, SLIDE, VAULT }

var kind: Kind = Kind.STAND
var settings: PlayerMovementSettings

## 0 standing to 1 crouched, moving at a constant rate.
var _crouch_progress: float = 0.0
var _slide_seconds: float = 0.0
var _slide_cooldown_left: float = 0.0


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings


## Advances the posture by one physics step. `horizontal_speed` is in m/s.
func update(input: MotorInput, horizontal_speed: float, delta: float) -> void:
	_slide_cooldown_left = maxf(_slide_cooldown_left - delta, 0.0)
	if kind == Kind.VAULT:
		return
	kind = _next_kind(input, horizontal_speed)
	if kind == Kind.SLIDE:
		_slide_seconds += delta
	var target: float = 1.0 if is_low() else 0.0
	_crouch_progress = move_toward(_crouch_progress, target, delta / settings.crouch_seconds)


## True in the postures that use the short collider.
func is_low() -> bool:
	return kind == Kind.CROUCH or kind == Kind.SLIDE


## 0 standing to 1 fully crouched, eased at both ends.
func get_crouch_amount() -> float:
	return smoothstep(0.0, 1.0, _crouch_progress)


## Collider height in metres.
func get_height() -> float:
	return lerpf(settings.stand_height, settings.crouch_height, get_crouch_amount())


## Collider height in metres of a body settled in posture `of_kind`: the
## crouched height for the low postures, the standing height otherwise. For
## peers that know only the reported posture, not how far through a change
## the body is.
static func height_for(of_kind: Kind, movement_settings: PlayerMovementSettings) -> float:
	var low: bool = of_kind == Kind.CROUCH or of_kind == Kind.SLIDE
	return movement_settings.crouch_height if low else movement_settings.stand_height


## Eye height above the feet in metres.
func get_eye_height() -> float:
	return lerpf(settings.stand_eye_height, settings.crouch_eye_height, get_crouch_amount())


func begin_vault() -> void:
	kind = Kind.VAULT


func end_vault() -> void:
	if kind == Kind.VAULT:
		kind = Kind.STAND


## Takes the posture another peer reports for its own player, and moves the
## crouch toward it at the usual rate, so both peers see the same transition.
func follow(new_kind: Kind, delta: float) -> void:
	kind = new_kind
	var target: float = 1.0 if is_low() else 0.0
	_crouch_progress = move_toward(_crouch_progress, target, delta / settings.crouch_seconds)


## Puts the body straight into a posture, with no transition. For spawns and
## checks.
func force(new_kind: Kind, crouch_progress: float) -> void:
	kind = new_kind
	_crouch_progress = clampf(crouch_progress, 0.0, 1.0)


func _next_kind(input: MotorInput, horizontal_speed: float) -> Kind:
	if kind == Kind.SLIDE:
		if _slide_continues(input, horizontal_speed):
			return Kind.SLIDE
		_slide_cooldown_left = settings.slide_cooldown

	var held_low: bool = _crouch_progress > 0.0 and not input.can_stand
	if input.wants_crouch or held_low:
		if _can_start_slide(input, horizontal_speed):
			_slide_seconds = 0.0
			return Kind.SLIDE
		return Kind.CROUCH
	if _can_sprint(input):
		return Kind.SPRINT
	return Kind.STAND


func _can_start_slide(input: MotorInput, horizontal_speed: float) -> bool:
	return (
		kind == Kind.SPRINT
		and input.on_floor
		and _slide_cooldown_left <= 0.0
		and horizontal_speed >= settings.slide_min_speed
	)


func _slide_continues(input: MotorInput, horizontal_speed: float) -> bool:
	return (
		input.wants_crouch
		and input.on_floor
		and horizontal_speed > settings.slide_end_speed
		and _slide_seconds < settings.slide_max_seconds
	)


## Sprinting needs the body upright and the input pointing mostly forward.
func _can_sprint(input: MotorInput) -> bool:
	return (
		input.wants_sprint
		and _crouch_progress <= 0.0
		and input.get_forward_share() >= settings.sprint_min_forward_share
	)
