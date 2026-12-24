class_name MonsterExpression
extends RefCounted
## What a monster's face, ears and limbs do in a state, over and above where
## MonsterPose has its body: nose up to howl, jaw open to strike and shut at
## the contact, a paw raised to rake, legs stretched in a leap, down on its
## side in death. Worked out from the state and the time into it alone, so
## every peer draws the same.
##
## Pure: holds no scene references.

## Where the head and ears are heading, degrees (see MonsterFigureSettings).
var head_pitch: float = 0.0
var ears: float = 0.0
## How far it holds its head aside to listen (MonsterFigureSettings.head_aside
## and head_cock), 0 to 1.
var aside: float = 1.0
## How far the jaw is open, degrees. In a strike it is exactly this: the
## teeth meet at the contact.
var jaw: float = 0.0
var jaw_is_exact: bool = false
## How far into a leap's stretch the legs are, 0 to 1.
var leap: float = 0.0
## Down from the leap and braking on its paws: from 1 as it lands to 0.
var skid: float = 0.0
## How far a raking paw is raised, and how far it has reached out, 0 to 1.
var rake_lift: float = 0.0
var rake_reach: float = 0.0
## How far it has gone over onto its side, 0 to 1.
var fall: float = 0.0
## How lame it goes, and how far it has lain down, 0 to 1.
var limp: float = 0.0
var lie: float = 0.0
## It breathes at least as hard as at this effort, 0 to 1.
var least_effort: float = 0.0
## Its chest is held still: the windup's breath in, and what follows it.
var holds_breath: bool = false
## Seconds until its paws must all be still, as they are from an attack's
## commit to its strike; INF when nothing holds them.
var still_in: float = INF


## Lets legs that a new state caught in the air come down, and ones folded
## under it straighten, at `rate` (shares a second) rather than at once:
## `raised` is [leap, rake_lift, rake_reach, lie] as they were `delta` s ago.
func ease_down(raised: Vector4, rate: float, delta: float) -> void:
	leap = maxf(leap, raised.x - rate * delta)
	rake_lift = maxf(rake_lift, raised.y - rate * delta)
	rake_reach = maxf(rake_reach, raised.z - rate * delta)
	lie = maxf(lie, raised.w - rate * delta)


## Works everything out for `state` (a MonsterStateId.Id) with its `param`
## and `aux`, `t` s into it, for a body `exertion` (0 to 1) out of breath.
func update(
	archetype: MonsterArchetype, settings: MonsterFigureSettings,
	state: int, t: float, aux: int, param: Vector3, exertion: float
) -> void:
	head_pitch = settings.carried_head_pitch
	ears = settings.ears_rest
	jaw = settings.pant_jaw * exertion
	jaw_is_exact = false
	aside = 1.0
	leap = 0.0
	skid = 0.0
	rake_lift = 0.0
	rake_reach = 0.0
	fall = 0.0
	limp = 0.0
	lie = 0.0
	least_effort = 0.0
	holds_breath = false
	still_in = INF
	match state:
		MonsterStateId.Id.ROAM:
			if is_equal_approx(param.y, MonsterStateId.SNIFF_PAUSE):
				head_pitch = settings.sniff_head_pitch
		MonsterStateId.Id.INVESTIGATE:
			ears = settings.ears_up
			if t < archetype.notice_seconds:
				head_pitch = settings.notice_head_pitch
		MonsterStateId.Id.SEARCH:
			head_pitch = settings.search_head_pitch
			ears = settings.ears_up
		MonsterStateId.Id.HOWL:
			if t < archetype.howl_seconds - archetype.pose.hold_ease_seconds:
				head_pitch = settings.howl_head_pitch
				jaw = settings.howl_jaw
			ears = settings.ears_pinned
			aside = 0.0
			holds_breath = true
		MonsterStateId.Id.HUNT, MonsterStateId.Id.RECOVER:
			ears = settings.ears_pinned
		MonsterStateId.Id.WINDUP:
			aside = 0.0
			_wind_up(settings, archetype.get_attack(aux), t)
		MonsterStateId.Id.STRIKE:
			aside = 0.0
			_strike(settings, archetype.get_attack(aux), t)
		MonsterStateId.Id.STAGGER:
			ears = settings.ears_pinned
			jaw = settings.stagger_jaw
		MonsterStateId.Id.YIELD:
			_yield(archetype, settings, aux, t)
		MonsterStateId.Id.DEAD:
			holds_breath = true
			aside = 0.0
			jaw = settings.windup_jaw
			# Buckles slowly, then drops.
			var share: float = clampf(t / maxf(archetype.collapse_seconds, 0.01), 0.0, 1.0)
			fall = share * share * (3.0 - 2.0 * share)


## Beaten: lame and panting on the way home, then down on its belly. Roused,
## it gets its legs under it again with its ears up.
func _yield(
	archetype: MonsterArchetype, settings: MonsterFigureSettings, aux: int, t: float
) -> void:
	ears = settings.yield_ears
	if aux == MonsterStateId.YIELD_RISING:
		lie = 1.0 - smoothstep(0.0, maxf(archetype.get_up_seconds, 0.01), t)
		ears = lerpf(settings.ears_up, settings.yield_ears, lie)
		head_pitch = lerpf(settings.carried_head_pitch, settings.lying_head_pitch, lie)
		least_effort = settings.lying_effort * lie
		return
	if aux == MonsterStateId.YIELD_LYING:
		lie = smoothstep(0.0, maxf(archetype.lie_down_seconds, 0.01), t)
	else:
		limp = 1.0
	head_pitch = lerpf(settings.yield_head_pitch, settings.lying_head_pitch, lie)
	least_effort = lerpf(settings.yield_effort, settings.lying_effort, lie)


func _wind_up(settings: MonsterFigureSettings, attack: MonsterAttack, t: float) -> void:
	head_pitch = settings.windup_head_pitch
	ears = settings.ears_pinned
	jaw = settings.windup_jaw
	holds_breath = true
	if attack == null:
		return
	still_in = maxf(attack.commit_at - t, 0.0)
	if attack.rakes:
		rake_lift = smoothstep(0.0, attack.commit_at, t)


func _strike(settings: MonsterFigureSettings, attack: MonsterAttack, t: float) -> void:
	head_pitch = settings.windup_head_pitch
	ears = settings.ears_pinned
	holds_breath = true
	if attack == null:
		return
	var contact: float = maxf(attack.contact_at, 0.01)
	jaw_is_exact = true
	if t < contact:
		# Wide by a third of the way in, and shut by the contact.
		var gape: float = smoothstep(0.0, contact * 0.35, t)
		gape *= 1.0 - smoothstep(contact * 0.75, contact, t)
		jaw = maxf(settings.strike_jaw * gape, settings.windup_jaw * (1.0 - t / contact))
	else:
		jaw = 0.0
	if attack.rakes:
		var back: float = smoothstep(contact, maxf(attack.travel_seconds, contact + 0.01), t)
		rake_reach = smoothstep(0.0, contact, t) * (1.0 - back)
		rake_lift = 1.0 - back
	else:
		var travel: float = maxf(attack.travel_seconds, 0.01)
		var lands: float = travel * settings.leap_share
		leap = sin(PI * clampf(t / lands, 0.0, 1.0)) if t < lands else 0.0
		if t >= lands:
			skid = clampf((travel - t) / maxf(travel - lands, 0.01), 0.0, 1.0)
