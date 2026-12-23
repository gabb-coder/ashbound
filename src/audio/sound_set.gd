class_name SoundSet
extends Resource
## One sound event: every part that sounds together when it happens (the
## crack of a shot and its echo, a footfall and the rattle of gear).
##
## A set is played by raising EventBus.noise_made, never directly, so that
## what players hear and what enemies hear are the same event.

## A part with fewer recordings than this repeats itself audibly.
const MIN_VARIATIONS: int = 3

## Stable name, for logs and tests.
@export var id: StringName = &""
@export var layers: Array[SoundLayer] = []
## Level at loudness 0, dB. Loudness 1 plays every part at its own level.
@export var quietest_db: float = -18.0
## How far away an enemy hears this at loudness 1, m. 0 for sounds too
## slight to give anyone away.
@export var hearing_radius: float = 0.0


## What is added to every part's level at `loudness` (0 to 1), dB.
func level_db(loudness: float) -> float:
	return lerpf(quietest_db, 0.0, clampf(loudness, 0.0, 1.0))


## How far away an enemy hears this at `loudness` (0 to 1), m.
func hearing_distance(loudness: float) -> float:
	return hearing_radius * clampf(loudness, 0.0, 1.0)


## Distance beyond which a listener hears none of it, m; INF when one of its
## parts carries without limit.
func carry_distance() -> float:
	var farthest: float = 0.0
	for layer: SoundLayer in layers:
		if layer != null:
			farthest = maxf(farthest, layer.max_distance if layer.max_distance > 0.0 else INF)
	return farthest


## What is wrong with this set, one line each; empty when it is sound.
func get_problems() -> PackedStringArray:
	var problems: PackedStringArray = []
	if id == &"":
		problems.append("has no id")
	if layers.is_empty():
		problems.append("has no layers")
	for index: int in layers.size():
		var layer: SoundLayer = layers[index]
		if layer == null:
			problems.append("layer %d is empty" % index)
			continue
		if layer.streams.size() < MIN_VARIATIONS:
			problems.append(
				"layer %d has %d recordings, fewer than %d"
				% [index, layer.streams.size(), MIN_VARIATIONS]
			)
		if layer.streams.has(null):
			problems.append("layer %d has a missing recording" % index)
	return problems
