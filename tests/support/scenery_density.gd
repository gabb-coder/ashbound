class_name SceneryDensity
extends RefCounted
## What somebody who stands at one spot of the open land has round him, for
## whoever asks whether it is full enough.

## A tree or clump counts as something against the sky from this height on, m.
const UPRIGHT: float = 4.0
## Nobody looks further than this for a kind of thing, m.
const NEAR: float = 25.0
## Nor for a place, m.
const FAR: float = 160.0
const DRAWN: Array[StringName] = ScatterKit.DRAWN_ONLY

var plan: SceneryPlan
## By chunk: what is in it, as Vector3 (x, z, height) for each figure.
var _known: Dictionary[Vector2i, Dictionary] = {}
var _drawn: Dictionary[Vector2i, Dictionary] = {}


func _init(of_plan: SceneryPlan) -> void:
	plan = of_plan


## How far from `at` the nearest thing of any kind is, the nearest upright one
## and the nearest place, and how many kinds there are within NEAR m.
func round_about(at: Vector2) -> Dictionary[StringName, float]:
	var kinds: Dictionary[StringName, bool] = {}
	var nearest: float = INF
	for coord: Vector2i in _chunks(at, NEAR):
		for some: Dictionary in [_solid_in(coord), _drawn_in(coord)]:
			for figure: StringName in some:
				var away: float = _nearest(some[figure], at)
				nearest = minf(nearest, away)
				if away <= NEAR:
					kinds[_kind_of(figure)] = true
	var upright: float = INF
	var place: float = INF
	for coord: Vector2i in _chunks(at, FAR):
		for site: ScenerySite in plan.cell(coord).sites:
			var away: float = at.distance_to(Vector2(site.at.origin.x, site.at.origin.z))
			place = minf(place, maxf(away - site.radius, 0.0))
			nearest = minf(nearest, maxf(away - site.radius, 0.0))
		var solid: Dictionary = _solid_in(coord)
		for figure: StringName in solid:
			var away: float = _nearest(solid[figure], at)
			if ScatterKit.layer_of(figure) == ScatterKit.WALLS:
				place = minf(place, away)
			elif ScatterKit.layer_of(figure) == ScatterKit.TREES:
				upright = minf(upright, _nearest(solid[figure], at, UPRIGHT))
	return {&"nearest": nearest, &"kinds": kinds.size(), &"upright": upright, &"place": place}


## Whether `at` is open land that chance may fill.
func may_be_filled(at: Vector2) -> bool:
	return (
		not plan.is_bare(TerrainSettings.chunk_at(at.x, at.y))
		and plan.clearing.allows(
			at, 3.0, plan.ground.height_at(at.x, at.y), UPRIGHT,
			SceneryClearing.SOLID | SceneryClearing.SEEDED | SceneryClearing.UPRIGHT
		)
	)


func _solid_in(coord: Vector2i) -> Dictionary:
	if not _known.has(coord):
		_known[coord] = _spots(plan.cell(coord).scatter)
	return _known[coord]


func _drawn_in(coord: Vector2i) -> Dictionary:
	if not _drawn.has(coord):
		var found: Dictionary = {}
		for layer: StringName in DRAWN:
			found.merge(_spots(plan.scatter(coord, layer)))
		_drawn[coord] = found
	return _drawn[coord]


static func _spots(scatter: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	for figure: StringName in scatter:
		var floats: PackedFloat32Array = scatter[figure]
		var spots: PackedVector3Array = PackedVector3Array()
		for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
			var scale: float = Vector3(floats[at], floats[at + 4], floats[at + 8]).length()
			spots.append(Vector3(
				floats[at + 3], floats[at + 11], ScatterKit.BODY[figure].y * scale
			))
		found[figure] = spots
	return found


static func _nearest(spots: PackedVector3Array, at: Vector2, least_high: float = 0.0) -> float:
	var least: float = INF
	for spot: Vector3 in spots:
		if spot.z >= least_high:
			least = minf(least, at.distance_squared_to(Vector2(spot.x, spot.y)))
	return sqrt(least)


## Two stones of other shapes are one kind of thing; bracken and grass are two.
static func _kind_of(figure: StringName) -> StringName:
	var layer: StringName = ScatterKit.layer_of(figure)
	return figure if layer in [ScatterKit.LITTER, ScatterKit.COVER] else layer


static func _chunks(at: Vector2, reach: float) -> Array[Vector2i]:
	var low: Vector2i = TerrainSettings.chunk_at(at.x - reach, at.y - reach)
	var high: Vector2i = TerrainSettings.chunk_at(at.x + reach, at.y + reach)
	var found: Array[Vector2i] = []
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			found.append(Vector2i(x, z))
	return found
