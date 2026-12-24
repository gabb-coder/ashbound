class_name NoiseEar
extends RefCounted
## One monster's ear: the sounds it has just heard, so that one sound
## repeated close by (a burst of fire) is heard once, and its own generator
## for how far off it places what it hears. The generator is seeded with the
## monster's network id, so a monster misplaces the same sounds the same way
## every run. Pure: times are the host's tick stamps, s; positions canonical.

## How many times as far as at rest it hears now, ×: more while the monster
## stands listening for more (DigState).
var keenness: float = 1.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The sounds it heard within the last coalesce_seconds: set id, where
## (canonical) and when (s), oldest first.
var _ids: Array[StringName] = []
var _positions: PackedVector3Array = PackedVector3Array()
var _times: PackedFloat64Array = PackedFloat64Array()


func _init(seed_value: int) -> void:
	_rng.seed = seed_value


## Whether a sound of set `id` at `at` (canonical) at `now` is a new one to
## this ear, and if it is, remembers it. It is not when the ear heard the
## same set within coalesce_distance of it less than coalesce_seconds ago.
func admits(id: StringName, at: Vector3, now: float, settings: PerceptionSettings) -> bool:
	_forget_before(now - settings.coalesce_seconds)
	for index: int in _ids.size():
		if _ids[index] == id and _positions[index].distance_to(at) <= settings.coalesce_distance:
			return false
	_ids.append(id)
	_positions.append(at)
	_times.append(now)
	return true


## How far off it places a sound `distance` m from its head this time, m
## (NoiseRules.misplacement, from this ear's own generator).
func misplacement(distance: float, settings: PerceptionSettings) -> Vector3:
	return NoiseRules.misplacement(distance, _rng, settings)


func _forget_before(time: float) -> void:
	var keep: int = 0
	while keep < _times.size() and _times[keep] <= time:
		keep += 1
	if keep == 0:
		return
	_ids = _ids.slice(keep)
	_positions = _positions.slice(keep)
	_times = _times.slice(keep)
