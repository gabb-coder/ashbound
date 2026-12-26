class_name LooseRoofSheet
extends AirMover
## A sheet of iron held by its upper nails. A hard gust gets under it, lifts
## it and lets it fall on the wall again. It is hinged along its own x and
## lies down along +z.

## The share of a flap it takes to lift; it falls in the rest.
const LIFTS: float = 0.62


func pose_at(now: float) -> void:
	basis = _rest * Basis(Vector3.RIGHT, -deg_to_rad(
		lift_at(now, Gusts.strength_at(now, place, gusts), phase, tune)
	))


## It strikes at the end of each flap.
func beats_at(now: float) -> int:
	return floori(now / tune.period + phase)


func loudness_at(now: float) -> float:
	var strength: float = Gusts.strength_at(now, place, gusts)
	return strength if strength >= tune.sounds_from else 0.0


## How far it is lifted, degrees, in wind of `strength`. Pure.
static func lift_at(now: float, strength: float, at_phase: float, by: AirMoverTune) -> float:
	if strength <= by.lifts_from:
		return 0.0
	var flaps: float = now / by.period + at_phase
	var into: float = flaps - floorf(flaps)
	var lifted: float = smoothstep(0.0, LIFTS, into)
	if into > LIFTS:
		lifted = 1.0 - pow((into - LIFTS) / (1.0 - LIFTS), 2.0)
	var share: float = (strength - by.lifts_from) / (1.0 - by.lifts_from)
	return by.degrees * share * lifted * lerpf(0.4, 1.0, Gusts.chance(floori(flaps), 5))
