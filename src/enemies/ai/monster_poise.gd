class_name MonsterPoise
extends RefCounted
## How much punishment a monster can still take before it is knocked off its
## feet (a heavy stagger), and whether it may be staggered at all now. Its
## host brain feeds it each hit it takes. Pure: every time is passed in, on
## one clock (the brain's pose stamps, session s).
##
## Each hit takes its damage × the archetype's zone_poise_scale for the zone
## it struck (a zone the table leaves out takes it one for one). Poise comes
## back at poise_regen_rate a second once poise_regen_delay has passed since
## the last hit, up to the archetype's poise. A hit that leaves it at 0 or
## less breaks it: take() says so and it is whole again. That happens only
## while a stagger may begin; otherwise it bottoms out at 0 and comes back
## from there as usual, so the next hit once one may breaks it. No stagger
## may begin while one runs, nor for
## stagger_immunity_seconds after it ends (staggered()). So the monster is
## never stagger-locked: damage still lands, it is only not knocked about.

var archetype: MonsterArchetype

## The poise the last hit left, and when that hit landed (-INF: none yet).
var _left: float = 0.0
var _last_hit: float = -INF
## Until when no stagger may begin, s.
var _immune_until: float = -INF


func _init(of_archetype: MonsterArchetype) -> void:
	archetype = of_archetype
	_left = archetype.poise


## Its poise at `now`: what the last hit left, plus what has come back since.
func value(now: float) -> float:
	if not is_finite(_last_hit):
		return _left
	var regrowing: float = now - _last_hit - archetype.poise_regen_delay
	if regrowing <= 0.0:
		return _left
	return minf(_left + regrowing * archetype.poise_regen_rate, archetype.poise)


## A hit of `amount` hp on `zone` lands at `now`. Returns whether it broke the
## poise (and so it is whole again), which it does only while may_stagger.
func take(amount: float, zone: StringName, now: float) -> bool:
	var scale: float = archetype.zone_poise_scale.get(zone, 1.0)
	_left = maxf(value(now) - maxf(amount, 0.0) * scale, 0.0)
	_last_hit = now
	if _left > 0.0 or not may_stagger(now):
		return false
	_left = archetype.poise
	return true


## Whether a stagger of any kind may begin at `now`.
func may_stagger(now: float) -> bool:
	return now >= _immune_until


## A stagger began; it ends at `ends_at` (s). None may begin until then, nor
## for stagger_immunity_seconds after.
func staggered(ends_at: float) -> void:
	_immune_until = ends_at + archetype.stagger_immunity_seconds
