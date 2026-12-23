class_name HaulExpression
extends MonsterExpression
## A fetcher's face and limbs while it has somebody: jaws closed round
## padding, looking them over, or sitting beside them. In every other state
## it is any Ashmaw's.

enum Doing { HUNTING, HAULING, LOOKING, SITTING }

const PATIENT_EARS: float = 58.0
const STRAINING_EARS: float = 14.0
const PATIENT_EFFORT: float = 0.35

var doing: Doing = Doing.HUNTING
var _is_gentle: bool = false
var tuning: HaulSettings


func _init(settings: HaulSettings) -> void:
	tuning = settings


## Whether it shows no teeth: looking you over, or sitting by you.
func is_gentle() -> bool:
	return _is_gentle


func update(
	archetype: MonsterArchetype, settings: MonsterFigureSettings,
	state: int, t: float, aux: int, param: Vector3, exertion: float
) -> void:
	super(archetype, settings, state, t, aux, param, exertion)
	_is_gentle = (
		doing in [Doing.LOOKING, Doing.SITTING] and state != MonsterStateId.Id.HOWL
	)
	if _is_gentle:
		jaw = 0.0
		jaw_is_exact = true
	match doing:
		Doing.HAULING:
			if state == MonsterStateId.Id.STRIKE:
				return
			jaw = tuning.grip_jaw
			jaw_is_exact = true
			head_pitch = tuning.haul_head_pitch
			ears = STRAINING_EARS
			# It works for it: it blows hard through its nose from the first step.
			least_effort = 0.8
		Doing.LOOKING:
			head_pitch = tuning.haul_head_pitch * 0.5
			ears = PATIENT_EARS
			least_effort = PATIENT_EFFORT
		Doing.SITTING:
			# It stays down on its haunches while it howls.
			lie = 1.0 if state == MonsterStateId.Id.HOWL else lie
			least_effort = PATIENT_EFFORT
			if state != MonsterStateId.Id.HOWL:
				ears = PATIENT_EARS
				head_pitch = settings.carried_head_pitch
