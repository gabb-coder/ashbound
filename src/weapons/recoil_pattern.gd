class_name RecoilPattern
extends Resource
## A weapon's recoil, authored shot by shot. Angles are degrees, times
## seconds, distances metres.
##
## The view part turns the wielder's aim, so it moves where the next shot
## goes. The model part only moves the weapon on screen.

@export_group("View")
## How far each shot of a burst pushes the aim upward: the first entry is
## the first shot.
@export var climb_degrees: PackedFloat32Array = PackedFloat32Array([0.6])
## How far each shot of a burst pushes the aim sideways; positive is right.
@export var drift_degrees: PackedFloat32Array = PackedFloat32Array([0.0])
## A burst longer than the pattern keeps repeating this many of its last
## shots.
@export_range(1, 64) var sustain_shots: int = 1
## How much each kick may differ from the pattern, as a share of it (0 to 1).
## Chance never adds a kick the pattern does not have.
@export_range(0.0, 1.0) var variation: float = 0.12
## A pause in firing this long starts the pattern again.
@export var reset_seconds: float = 0.3
## How fast a kick turns the aim, degrees per second.
@export var kick_speed: float = 40.0
## Share of each kick the aim settles back by afterwards (0 to 1).
@export_range(0.0, 1.0) var recovery: float = 0.5
## How fast the aim settles back, degrees per second.
@export var recovery_speed: float = 6.0
## Share of the kick kept with the sights at the eye (0 to 1).
@export_range(0.0, 1.0) var aimed_scale: float = 0.85
## Share of the kick kept when fully crouched (0 to 1).
@export_range(0.0, 1.0) var crouch_scale: float = 0.8

@export_group("Camera")
## How hard the heaviest shot of the pattern jolts the camera, as a share of
## a full shake (0 to 1). Cosmetic: unlike the view part it never moves the
## aim.
@export_range(0.0, 1.0) var camera_shake: float = 0.45

@export_group("Model")
## How far the heaviest shot of the pattern pushes the weapon model back.
@export var model_back: float = 0.05
## How far it tips the muzzle up.
@export var model_up_degrees: float = 3.0
## How far it rolls the weapon, towards the side the shot drifts to.
@export var model_roll_degrees: float = 1.5
## How fast the model recovers, per second.
@export var model_recover_rate: float = 16.0


## The kick of shot number `index` of a burst, counting from 0, in degrees:
## X is drift to the right, Y is climb.
func kick_of(index: int) -> Vector2:
	return Vector2(_entry(drift_degrees, index), _entry(climb_degrees, index))


## How heavy shot `index` is next to the heaviest of the pattern, 0 to 1.
func weight_of(index: int) -> float:
	var heaviest: float = 0.0
	for climb: float in climb_degrees:
		heaviest = maxf(heaviest, absf(climb))
	return absf(_entry(climb_degrees, index)) / heaviest if heaviest > 0.0 else 0.0


func _entry(values: PackedFloat32Array, index: int) -> float:
	if values.is_empty():
		return 0.0
	if index < values.size():
		return values[index]
	var sustained: int = mini(sustain_shots, values.size())
	return values[values.size() - sustained + (index - values.size()) % sustained]


## Share of the recoil that the hold of a body doing what `state` says lets
## through: less with the sights at the eye, and less crouched.
func hold_scale(state: MovementState) -> float:
	return (
		lerpf(1.0, aimed_scale, state.aim_amount)
		* lerpf(1.0, crouch_scale, state.crouch_amount)
	)
