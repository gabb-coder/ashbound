class_name GearFoley
extends RefCounted
## Works out when a body's clothing and kit shift, and how loudly, from its
## MovementState: on a change of stance, and as the weapon starts up to the
## eye or back down.
##
## Holds no reference to the scene.

## Aim amounts closer together than this count as the weapon holding still.
const AIM_STILL: float = 0.0001

var _settings: FoleySettings
var _looked: bool = false
var _stance: PlayerStance.Kind = PlayerStance.Kind.STAND
var _aim_amount: float = 0.0
## Which way the weapon last moved: 1 up to the eye, -1 down, 0 not yet.
var _aim_direction: int = 0


func _init(settings: FoleySettings) -> void:
	_settings = settings


## How loudly the gear shifted since the last call, 0 for not at all. Call
## once for each step of `state`.
func update(state: MovementState) -> float:
	var loudness: float = 0.0
	if _looked and state.stance != _stance:
		loudness = stance_shift(_stance, state.stance)
	var moved: float = state.aim_amount - _aim_amount
	var direction: int = 0 if absf(moved) <= AIM_STILL else int(signf(moved))
	if _looked and direction != 0 and direction != _aim_direction:
		loudness = maxf(loudness, _settings.aim_shift)
	if direction != 0:
		_aim_direction = direction
	_looked = true
	_stance = state.stance
	_aim_amount = state.aim_amount
	return loudness


## Loudness of going from one stance to another. A slide is heard as the
## body on the ground, not as gear.
func stance_shift(from: PlayerStance.Kind, to: PlayerStance.Kind) -> float:
	if to == PlayerStance.Kind.VAULT:
		return _settings.vault_shift
	if to == PlayerStance.Kind.SLIDE:
		return 0.0
	if to == PlayerStance.Kind.CROUCH or from == PlayerStance.Kind.CROUCH:
		return _settings.crouch_shift
	if from == PlayerStance.Kind.SLIDE or from == PlayerStance.Kind.VAULT:
		return _settings.crouch_shift
	return _settings.sprint_shift
