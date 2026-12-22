class_name PlayerStance
extends RefCounted
## Which posture the body is in, and how far through a change of posture it
## is. Collider height, eye height and speed all follow from this one state,
## so they change together.
##
## SLIDE is chosen by crouching at a sprint, and is forced on a body on a
## face too steep to stand on. DOWNED is never chosen from input: only
## `set_downed` (the host's verdict) enters or leaves it. It comes last so the
## other values, which are sent to other peers, keep their numbers.
##
## Holds no reference to the scene.

enum Kind { STAND, CROUCH, SPRINT, SLIDE, VAULT, DOWNED }

var kind: Kind = Kind.STAND
var settings: PlayerMovementSettings

## 0 standing to 1 crouched, moving at a constant rate.
var _crouch_progress: float = 0.0
## 0 up to 1 fully down, moving at a constant rate of 1 / downed_seconds.
var _downed_progress: float = 0.0
var _slide_seconds: float = 0.0
var _slide_cooldown_left: float = 0.0
## Seconds spent on a face too steep to stand on, up to
## `steep_slide_seconds`, running back down off it.
var _steep_seconds: float = 0.0
## True from the end of that time on a face to the end of it off one.
var _on_steep: bool = false


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings


## Advances the posture by one physics step. `horizontal_speed` is in m/s.
## While downed, input changes nothing: the body only settles to the ground.
func update(input: MotorInput, horizontal_speed: float, delta: float) -> void:
	_slide_cooldown_left = maxf(_slide_cooldown_left - delta, 0.0)
	_advance_downed(delta)
	_advance_steep(input.is_on_steep(), delta)
	if kind == Kind.VAULT:
		return
	if kind != Kind.DOWNED:
		kind = _next_kind(input, horizontal_speed)
	if kind == Kind.SLIDE:
		_slide_seconds += delta
	var target: float = 1.0 if is_low() else 0.0
	_crouch_progress = move_toward(_crouch_progress, target, delta / settings.crouch_seconds)


## Puts the body down, or lets it get up. Getting up goes to a crouch first,
## so a body under something low stays low.
func set_downed(downed: bool) -> void:
	if downed:
		kind = Kind.DOWNED
	elif kind == Kind.DOWNED:
		kind = Kind.CROUCH


## True in the postures that use a short collider.
func is_low() -> bool:
	return kind == Kind.CROUCH or kind == Kind.SLIDE or kind == Kind.DOWNED


## 0 standing to 1 fully crouched, eased at both ends.
func get_crouch_amount() -> float:
	return smoothstep(0.0, 1.0, _crouch_progress)


## 0 up to 1 fully down, eased at both ends.
func get_downed_amount() -> float:
	return smoothstep(0.0, 1.0, _downed_progress)


## Collider height in metres.
func get_height() -> float:
	var upright: float = lerpf(settings.stand_height, settings.crouch_height, get_crouch_amount())
	return lerpf(upright, settings.downed_height, get_downed_amount())


## Collider height in metres of a body settled in posture `of_kind`: the
## crouched height for crouching and sliding, the downed height when down,
## the standing height otherwise. For peers that know only the reported
## posture, not how far through a change the body is.
static func height_for(of_kind: Kind, movement_settings: PlayerMovementSettings) -> float:
	if of_kind == Kind.DOWNED:
		return movement_settings.downed_height
	var low: bool = of_kind == Kind.CROUCH or of_kind == Kind.SLIDE
	return movement_settings.crouch_height if low else movement_settings.stand_height


## Eye height above the feet in metres.
func get_eye_height() -> float:
	var upright: float = lerpf(
		settings.stand_eye_height, settings.crouch_eye_height, get_crouch_amount()
	)
	return lerpf(upright, settings.downed_eye_height, get_downed_amount())


func begin_vault() -> void:
	kind = Kind.VAULT


func end_vault() -> void:
	if kind == Kind.VAULT:
		kind = Kind.STAND


## Ends a slide or a vault, for a body that was just placed somewhere else.
## A downed body stays down.
func interrupt() -> void:
	end_vault()
	if kind == Kind.SLIDE:
		kind = Kind.CROUCH
	_slide_seconds = 0.0
	_steep_seconds = 0.0
	_on_steep = false


## Takes the posture another peer reports for its own player, and moves the
## crouch and the fall to the ground toward it at the usual rates, so both
## peers see the same transition.
func follow(new_kind: Kind, delta: float) -> void:
	kind = new_kind
	_advance_downed(delta)
	var target: float = 1.0 if is_low() else 0.0
	_crouch_progress = move_toward(_crouch_progress, target, delta / settings.crouch_seconds)


## Puts the body straight into a posture, with no transition. For spawns and
## checks.
func force(new_kind: Kind, crouch_progress: float) -> void:
	kind = new_kind
	_crouch_progress = clampf(crouch_progress, 0.0, 1.0)
	_downed_progress = 1.0 if new_kind == Kind.DOWNED else 0.0


## Moves the fall to the ground on by `delta` seconds: toward down while
## DOWNED, back up otherwise.
func _advance_downed(delta: float) -> void:
	var target: float = 1.0 if kind == Kind.DOWNED else 0.0
	_downed_progress = move_toward(_downed_progress, target, delta / settings.downed_seconds)


func _advance_steep(is_on_steep: bool, delta: float) -> void:
	var target: float = settings.steep_slide_seconds if is_on_steep else 0.0
	_steep_seconds = move_toward(_steep_seconds, target, delta)
	if _steep_seconds == target:
		_on_steep = is_on_steep


func _next_kind(input: MotorInput, horizontal_speed: float) -> Kind:
	if _on_steep:
		# At the foot of the face it can run on as an ordinary slide.
		_slide_seconds = 0.0
		return Kind.SLIDE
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
