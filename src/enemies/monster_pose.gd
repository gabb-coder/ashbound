class_name MonsterPose
extends RefCounted
## Where a monster's hitboxes are at a moment of a state, worked out the same
## way on every peer: the host poses them after it moves the monster, and a
## client poses its copy at its view time, so a rewound round meets the body
## the shooter saw. Pure and deterministic: it reads only its arguments, and
## identical arguments give identical answers.
##
## Positions are root-local metres, with the root on the ground and forward
## = −Z. Times are seconds into the state. Every amount comes from the
## archetype: its MonsterPoseSettings, and the attack's own pose fields in
## WINDUP and STRIKE. The throat sac hangs under the jaw, so it always moves
## with the head; the belly rides the spine between the chest and haunches.

## Hitbox slots, in the order apply() fills them.
const THROAT: int = 0
const HEAD: int = 1
const CHEST: int = 2
const BELLY: int = 3
const HAUNCH: int = 4
const COUNT: int = 5
## The hitbox nodes' names, slot by slot.
const NAMES: PackedStringArray = ["Throat", "Head", "Chest", "Belly", "Haunch"]

## Keys of the Dictionary body_offsets returns. Drops are metres down, rises
## and reaches metres up and forward along the neck; the head's turn is
## radians added to its yaw before the clamp; its push is a root-space
## Vector3 in metres; the throat's radius is metres.
const CHEST_DROP: StringName = &"chest_drop"
const HAUNCH_DROP: StringName = &"haunch_drop"
const HEAD_RISE: StringName = &"head_rise"
const HEAD_FORWARD: StringName = &"head_forward"
const HEAD_TURN: StringName = &"head_turn"
const HEAD_PUSH: StringName = &"head_push"
const THROAT_RADIUS: StringName = &"throat_radius"


## Fills `out_centres` and `out_radii` with the hitboxes' root-local centres
## and radii, slot by slot, `state_time` s into `state` (a MonsterStateId.Id).
## `aux` and `param` are the state's own (see MonsterStateId). `head_yaw` is
## the head's turn from straight ahead in radians, positive to the left; the
## head and throat turn about the archetype's head pivot by it, plus any
## turn the state adds, clamped to ±max_head_yaw.
static func apply(
	archetype: MonsterArchetype, state: int, state_time: float, aux: int, param: Vector3,
	head_yaw: float, out_centres: PackedVector3Array, out_radii: PackedFloat32Array
) -> void:
	var settings: MonsterPoseSettings = archetype.pose
	var offsets: Dictionary = body_offsets(archetype, state, state_time, aux, param)
	var turn_offset: float = offsets[HEAD_TURN]
	var limit: float = deg_to_rad(archetype.max_head_yaw)
	var looking: float = head_yaw if is_finite(head_yaw) else 0.0
	var yaw: float = clampf(looking + turn_offset, -limit, limit)
	var turn: Basis = Basis(Vector3.UP, yaw)
	var head_rise: float = offsets[HEAD_RISE]
	var head_forward: float = offsets[HEAD_FORWARD]
	var neck: Vector3 = Vector3(0.0, head_rise, -head_forward)
	var push: Vector3 = offsets[HEAD_PUSH]
	var pivot: Vector3 = archetype.head_pivot
	var chest_drop: float = offsets[CHEST_DROP]
	var haunch_drop: float = offsets[HAUNCH_DROP]
	var belly_drop: float = lerpf(haunch_drop, chest_drop, settings.belly_chest_share())

	out_centres.resize(COUNT)
	out_centres[THROAT] = pivot + turn * (settings.throat_centre + neck - pivot) + push
	out_centres[HEAD] = pivot + turn * (settings.head_centre + neck - pivot) + push
	out_centres[CHEST] = settings.chest_centre + Vector3.DOWN * chest_drop
	out_centres[BELLY] = settings.belly_centre + Vector3.DOWN * belly_drop
	out_centres[HAUNCH] = settings.haunch_centre + Vector3.DOWN * haunch_drop
	out_radii.resize(COUNT)
	out_radii[THROAT] = offsets[THROAT_RADIUS]
	out_radii[HEAD] = settings.head_radius
	out_radii[CHEST] = settings.chest_radius
	out_radii[BELLY] = settings.belly_radius
	out_radii[HAUNCH] = settings.haunch_radius


## How far the body parts move from rest `state_time` s into `state`, keyed
## by the constants above: what apply() places the hitboxes by, and what the
## figure poses its body by so the two agree. DEAD, HUNT, SEARCH and RECOVER
## stand at rest (a corpse's hitboxes are off).
static func body_offsets(
	archetype: MonsterArchetype, state: int, state_time: float, aux: int, param: Vector3
) -> Dictionary:
	var settings: MonsterPoseSettings = archetype.pose
	var t: float = maxf(state_time, 0.0) if is_finite(state_time) else 0.0
	var offsets: Dictionary = {
		CHEST_DROP: 0.0, HAUNCH_DROP: 0.0, HEAD_RISE: 0.0, HEAD_FORWARD: 0.0,
		HEAD_TURN: 0.0, HEAD_PUSH: Vector3.ZERO, THROAT_RADIUS: settings.throat_radius,
	}
	match state:
		MonsterStateId.Id.ROAM:
			if is_equal_approx(param.y, MonsterStateId.SNIFF_PAUSE):
				var sniff: float = _held(t, INF, settings.hold_ease_seconds)
				offsets[HEAD_RISE] = -settings.sniff_head_drop * sniff
		MonsterStateId.Id.INVESTIGATE:
			var notice: float = _held(t, archetype.notice_seconds, settings.hold_ease_seconds)
			offsets[HEAD_RISE] = settings.notice_head_rise * notice
		MonsterStateId.Id.HOWL:
			_howl(offsets, archetype, t)
		MonsterStateId.Id.WINDUP:
			_windup(offsets, settings, archetype.get_attack(aux), t)
		MonsterStateId.Id.STRIKE:
			_strike(offsets, settings, archetype.get_attack(aux), t)
		MonsterStateId.Id.STAGGER:
			_stagger(offsets, archetype, aux, param, t)
		MonsterStateId.Id.YIELD:
			_yield(offsets, archetype, aux, t)
		MonsterStateId.Id.DIG:
			if aux == MonsterStateId.DIG_DIGGING and archetype.dig != null:
				DigMotion.pose(offsets, archetype.dig, t)
			elif aux == MonsterStateId.DIG_LISTENING and archetype.dig != null:
				offsets[HEAD_RISE] = DigMotion.lifted(archetype.dig, t)
	return offsets


## Sat back, head thrown up and back, the throat sac pulsing.
static func _howl(offsets: Dictionary, archetype: MonsterArchetype, t: float) -> void:
	var settings: MonsterPoseSettings = archetype.pose
	var held: float = _held(t, archetype.howl_seconds, settings.hold_ease_seconds)
	offsets[HAUNCH_DROP] = settings.howl_haunch_drop * held
	offsets[CHEST_DROP] = -settings.howl_chest_rise * held
	offsets[HEAD_RISE] = settings.howl_head_rise * held
	offsets[HEAD_FORWARD] = -settings.howl_head_back * held
	var pulse: float = settings.howl_throat_pulse * sin(TAU * settings.howl_pulse_rate * t)
	offsets[THROAT_RADIUS] = lerpf(
		settings.throat_radius, settings.howl_throat_radius + pulse, held
	)


## Crouched to spring, head cocked if the attack says so, the sac swelling
## until the commit. After the commit nothing moves: the body is frozen.
static func _windup(
	offsets: Dictionary, settings: MonsterPoseSettings, attack: MonsterAttack, t: float
) -> void:
	if attack == null:
		return
	_crouch(offsets, attack, _ease(0.0, attack.windup_ease_seconds, t))
	if attack.inflates_throat:
		var swell: float = _ramp(attack.inflate_from, attack.commit_at, t)
		offsets[THROAT_RADIUS] = lerpf(
			settings.throat_radius, settings.throat_inflated_radius, swell
		)


## The crouch and the cocked head let go by the contact, when the head and
## throat reach furthest forward; they draw back by the end of the travel,
## and the sac empties over it.
static func _strike(
	offsets: Dictionary, settings: MonsterPoseSettings, attack: MonsterAttack, t: float
) -> void:
	if attack == null:
		return
	var to_contact: float = _ease(0.0, attack.contact_at, t)
	_crouch(offsets, attack, 1.0 - to_contact)
	var reach: float = to_contact - _ease(attack.contact_at, attack.travel_seconds, t)
	offsets[HEAD_FORWARD] = attack.strike_reach * reach
	var swollen: float = (
		settings.throat_inflated_radius if attack.inflates_throat else settings.throat_radius
	)
	offsets[THROAT_RADIUS] = lerpf(
		swollen, settings.throat_radius, _ramp(0.0, attack.travel_seconds, t)
	)


## Light: the head and throat knocked along the hit (`param`, root space)
## and back. Heavy: chest and head driven down for the whole stagger.
static func _stagger(
	offsets: Dictionary, archetype: MonsterArchetype, aux: int, param: Vector3, t: float
) -> void:
	var settings: MonsterPoseSettings = archetype.pose
	if aux == MonsterStateId.STAGGER_HEAVY:
		var held: float = _held(t, archetype.heavy_stagger_seconds, settings.hold_ease_seconds)
		offsets[CHEST_DROP] = settings.heavy_chest_drop * held
		offsets[HEAD_RISE] = -settings.heavy_head_drop * held
		return
	if not param.is_finite() or param.is_zero_approx():
		return
	var knock: float = (
		_ease(0.0, settings.light_push_seconds, t)
		- _ease(settings.light_push_seconds, archetype.light_stagger_seconds, t)
	)
	offsets[HEAD_PUSH] = param.normalized() * settings.light_head_push * knock


## Beaten: head and shoulders sunk. Lying down it goes on from there, its
## chest first and its haunches after. It gets up to its full height in the
## same order.
static func _yield(
	offsets: Dictionary, archetype: MonsterArchetype, aux: int, t: float
) -> void:
	var settings: MonsterPoseSettings = archetype.pose
	if aux == MonsterStateId.YIELD_RISING:
		var up: float = archetype.get_up_seconds
		var front_down: float = 1.0 - _ease(0.0, up * 0.7, t)
		offsets[CHEST_DROP] = settings.lying_chest_drop * front_down
		offsets[HEAD_RISE] = -settings.lying_head_drop * front_down
		offsets[HAUNCH_DROP] = settings.lying_haunch_drop * (1.0 - _ease(up * 0.3, up, t))
		return
	if aux != MonsterStateId.YIELD_LYING:
		var tired: float = _ease(0.0, settings.yield_ease_seconds, t)
		offsets[CHEST_DROP] = settings.yield_chest_drop * tired
		offsets[HEAD_RISE] = -settings.yield_head_drop * tired
		return
	var seconds: float = archetype.lie_down_seconds
	var front: float = _ease(0.0, seconds * 0.7, t)
	offsets[CHEST_DROP] = lerpf(settings.yield_chest_drop, settings.lying_chest_drop, front)
	offsets[HEAD_RISE] = -lerpf(settings.yield_head_drop, settings.lying_head_drop, front)
	offsets[HAUNCH_DROP] = settings.lying_haunch_drop * _ease(seconds * 0.3, seconds, t)


## The attack's windup crouch and head turn, `amount` (0 to 1) of the way in.
static func _crouch(offsets: Dictionary, attack: MonsterAttack, amount: float) -> void:
	offsets[CHEST_DROP] = attack.windup_chest_drop * amount
	offsets[HEAD_RISE] = -attack.windup_head_drop * amount
	offsets[HAUNCH_DROP] = attack.windup_haunch_drop * amount
	offsets[HEAD_TURN] = deg_to_rad(attack.windup_head_turn) * amount


## 0 to 1 and back for a pose held through a state `duration` s long (INF:
## until the state ends): eased in over `ease_seconds` from its start and out
## over the same before its end.
static func _held(t: float, duration: float, ease_seconds: float) -> float:
	var rise: float = _ease(0.0, ease_seconds, t)
	if is_inf(duration):
		return rise
	return rise * (1.0 - _ease(duration - ease_seconds, duration, t))


## smoothstep from `from` to `to`, and a clean step when they meet.
static func _ease(from: float, to: float, t: float) -> float:
	if to <= from:
		return 1.0 if t >= to else 0.0
	return smoothstep(from, to, t)


## A straight ramp from 0 at `from` to 1 at `to`, held either side.
static func _ramp(from: float, to: float, t: float) -> float:
	if to <= from:
		return 1.0 if t >= to else 0.0
	return clampf((t - from) / (to - from), 0.0, 1.0)
