extends RefCounted
## For find_valley.gd: fits the levelled places to a valley that
## valley_search.gd found, and measures what came of it on the ground itself.

const Search: GDScript = preload("res://tools/story/valley_search.gd")
const Route: GDScript = preload("res://tools/story/valley_route.gd")
## A blend longer than this swallows the hill it is in, m.
const LONGEST_BLEND: float = 110.0
const BLEND_STEP: float = 15.0
## The ground is looked at only every few metres: some spots are worse.
const SPARE: float = 1.15
## A longer blend has to spare this share of the ground from being steep.
const WORTH_LONGER: float = 0.03
## No more than this share of a levelled place and its edge is to be steeper
## than so many degrees.
const MOST_STEEP: float = 0.2
const STEEP_DEGREES: float = 28.0
const SHORTEST_BLEND: float = 15.0
const FARM_RADIUS: float = 40.0
## Half the width of the gully's floor, and its length, m.
const GULLY_RADIUS: float = 14.0
const GULLY_LENGTH: float = 60.0
const TOP_RADIUS: float = 10.0
## Where the player leaves the yard for the farm, and comes home to, m.
const YARD_OUT: Vector2 = Vector2(-20.0, -100.0)
const YARD_IN: Vector2 = Vector2(20.0, -90.0)
const BARN_HEIGHT: float = 3.0

var layout: SiteLayout
var ground: TerrainGenerator
var route: Route
## By name, a Route.Leg each: out, up, on, across, home.
var legs: Dictionary = {}
## What is wrong with it, or "".
var fault: String = ""
var overlook: Vector2
## How much of the farm is in sight from the overlook, of 25 points.
var farm_in_sight: int = 0
## How much of what the lookout has to see it sees, of 8.
var yard_in_sight: int = 0


func _init(valley: Search.Valley) -> void:
	var natural: TerrainGenerator = TerrainGenerator.new(
		preload("res://src/world/default_terrain.tres"), valley.ground_seed
	)
	layout = SiteLayout.new()
	layout.world_seed = valley.ground_seed
	var half: Vector2 = (valley.gully * GULLY_LENGTH / 2.0).round()
	for stamp: SiteStamp in [
		_fitted(natural, &"farm", valley.farm, Vector2.ZERO, FARM_RADIUS, LONGEST_BLEND),
		_fitted(natural, &"kennels", valley.kennels - half, half * 2.0, GULLY_RADIUS, 0.0),
		_fitted(natural, &"high_ear", valley.high_ear, Vector2.ZERO, TOP_RADIUS, 0.0),
	]:
		if stamp == null:
			fault = "too uneven to level"
			return
		layout.stamps.append(stamp)
	ground = TerrainGenerator.new(natural.settings, valley.ground_seed, layout)
	overlook = valley.overlook
	_look_from_overlook(valley.farm)
	_look_from_high_ear(valley.high_ear)
	if yard_in_sight < Search.SEEN_FROM_HIGH_EAR.size():
		fault = "the yard is not in sight from High Ear"
		return
	_walk(valley)


func score() -> float:
	var above: float = on_ground(overlook, 0.0).y - layout.get_stamp(&"farm").level
	var total: float = farm_in_sight / 5.0 - absf(above - 14.0) / 3.0
	total -= layout.get_stamp(&"farm").blend / 30.0
	for name: String in legs:
		var leg: Route.Leg = legs[name]
		total -= maxf(leg.steepest - 24.0, 0.0) + 10.0 * leg.steep_share
	return total


## The stamp with the shortest blend that is long enough, or with a longer one
## (up to `longest_blend`) where that makes its edge much gentler. Null when
## too much of it would still be steep, but for a place that is to lie among
## steep ground (0 for `longest_blend`).
static func _fitted(
	natural: TerrainGenerator, id: StringName, centre: Vector2, run: Vector2, radius: float,
	longest_blend: float
) -> SiteStamp:
	var stamp: SiteStamp = SiteStamp.new()
	stamp.id = id
	stamp.centre = centre
	stamp.run = run
	stamp.inner_radius = radius
	stamp.blend = 0.0
	stamp.level = _mean_height(natural, stamp)
	var difference: Array[float] = [0.0]
	_each_metre(stamp, func(x: float, z: float) -> void:
		difference[0] = maxf(difference[0], absf(natural.height_at(x, z) - stamp.level)))
	var enough: float = SiteStamp.BLEND_PER_HEIGHT * difference[0] * SPARE
	stamp.blend = maxf(ceilf(enough / 5.0) * 5.0, SHORTEST_BLEND)
	var best: SiteStamp = stamp.duplicate()
	var least: float = steep_share(natural, stamp)
	while stamp.blend + BLEND_STEP <= longest_blend:
		stamp.blend += BLEND_STEP
		var steep: float = steep_share(natural, stamp)
		if steep < least - WORTH_LONGER:
			least = steep
			best = stamp.duplicate()
	return best if least <= MOST_STEEP or longest_blend == 0.0 else null


## Share of the ground that `stamp` changes which is steeper afterwards than
## one likes to walk, by nature or not.
static func steep_share(natural: TerrainGenerator, stamp: SiteStamp) -> float:
	var count: Array[int] = [0, 0]
	var limit: float = tan(deg_to_rad(STEEP_DEGREES)) ** 2
	_each_metre(stamp, func(x: float, z: float) -> void:
		var here: float = stamp.shape(x, z, natural.height_at(x, z))
		var east: float = stamp.shape(x + 1.0, z, natural.height_at(x + 1.0, z)) - here
		var south: float = stamp.shape(x, z + 1.0, natural.height_at(x, z + 1.0)) - here
		count[0] += 1
		count[1] += 1 if east * east + south * south > limit else 0)
	return float(count[1]) / count[0]


## Calls `look` with a point every few metres of what `stamp` changes.
static func _each_metre(stamp: SiteStamp, look: Callable) -> void:
	var bounds: Rect2 = stamp.bounds()
	for x: int in range(int(bounds.position.x), int(bounds.end.x), 4):
		for z: int in range(int(bounds.position.y), int(bounds.end.y), 4):
			if stamp.distance_to(x, z) <= stamp.outer_radius():
				look.call(float(x), float(z))


## Mean height of the ground to be levelled, to half a metre.
static func _mean_height(natural: TerrainGenerator, stamp: SiteStamp) -> float:
	var heights: Array[float] = []
	_each_metre(stamp, func(x: float, z: float) -> void: heights.append(natural.height_at(x, z)))
	var sum: float = 0.0
	for height: float in heights:
		sum += height
	return snappedf(sum / heights.size(), 0.5)

func _look_from_overlook(farm: Vector2) -> void:
	var eyes: Vector3 = on_ground(overlook, Search.EYES)
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			var to: Vector3 = on_ground(farm + Vector2(x, z) * 15.0, 1.0)
			farm_in_sight += 0 if ground.cast(eyes, to).is_finite() else 1


func _look_from_high_ear(high_ear: Vector2) -> void:
	var eyes: Vector3 = on_ground(high_ear, Search.EYES)
	for target: Vector3 in Search.SEEN_FROM_HIGH_EAR:
		yard_in_sight += 0 if ground.cast(eyes, target).is_finite() else 1


func _walk(valley: Search.Valley) -> void:
	route = Route.new(ground)
	for part: Array in [
		["out", YARD_OUT, valley.farm], ["up", valley.farm, overlook],
		["on", valley.farm, valley.kennels], ["across", valley.kennels, valley.high_ear],
		["home", valley.high_ear, YARD_IN],
	]:
		var leg: Route.Leg = route.leg(part[1], part[2])
		if leg == null:
			fault = "no gentle way: " + part[0]
			return
		legs[part[0]] = leg


func on_ground(at: Vector2, above: float) -> Vector3:
	return Vector3(at.x, ground.ground_height(at.x, at.y) + above, at.y)
