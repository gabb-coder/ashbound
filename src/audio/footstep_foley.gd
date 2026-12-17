class_name FootstepFoley
extends RefCounted
## Works out what a body's feet did on a step, and how loudly, from its
## MovementState: the same record the camera's bob and the figure's legs
## read, so a footfall is heard on the step it is seen.
##
## Holds no reference to the scene.

enum Kind { FOOTFALL, JUMP, LANDING, SLIDE }

var _settings: FoleySettings
## Footfalls the body had made when last looked at; -1 before the first look.
var _steps_seen: int = -1
var _was_on_floor: bool = true
var _stance: PlayerStance.Kind = PlayerStance.Kind.STAND


func _init(settings: FoleySettings) -> void:
	_settings = settings


## What the feet did since the last call. Call once for each step of
## `state`.
func update(state: MovementState) -> Array[Footwork]:
	var done: Array[Footwork] = []
	var arrived: bool = _stance == PlayerStance.Kind.VAULT and state.stance != _stance
	if state.landing_speed >= _settings.quiet_landing_speed:
		done.append(Footwork.new(Kind.LANDING, landing_loudness(state.landing_speed)))
	elif _steps_seen >= 0 and state.on_floor and (state.step_count > _steps_seen or arrived):
		done.append(Footwork.new(Kind.FOOTFALL, footfall_loudness(state)))
	if _was_on_floor and not state.on_floor and state.velocity.y >= _settings.jump_min_speed:
		done.append(Footwork.new(Kind.JUMP, _settings.jump_loudness))
	if state.stance == PlayerStance.Kind.SLIDE and _stance != PlayerStance.Kind.SLIDE:
		var speed: float = state.get_horizontal_speed()
		done.append(Footwork.new(Kind.SLIDE, clampf(speed / _settings.slide_full_speed, 0.0, 1.0)))
	_steps_seen = state.step_count
	_was_on_floor = state.on_floor
	_stance = state.stance
	return done


## Loudness of a footfall for a body moving as `state` says: louder the
## nearer a sprint, quieter the lower the crouch.
func footfall_loudness(state: MovementState) -> float:
	var gait: float = lerpf(_settings.walk_loudness, _settings.sprint_loudness, state.sprint_share)
	return gait * lerpf(1.0, _settings.crouch_scale, state.crouch_amount)


## Loudness of meeting the ground at `speed` m/s downward.
func landing_loudness(speed: float) -> float:
	var hardness: float = inverse_lerp(
		_settings.soft_landing_speed, _settings.hard_landing_speed, speed
	)
	return lerpf(_settings.soft_landing_loudness, 1.0, clampf(hardness, 0.0, 1.0))


## One thing the feet did.
class Footwork:
	extends RefCounted
	var kind: Kind
	## 0 to 1.
	var loudness: float

	func _init(what: Kind, how_loud: float) -> void:
		kind = what
		loudness = how_loud
