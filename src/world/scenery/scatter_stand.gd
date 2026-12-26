class_name ScatterStand
extends RefCounted
## Puts one thing of the scatter down: works out how it is turned, how it leans
## and how deep it sits, and writes it into a SceneryCell, both where it is
## solid and what whoever draws it wants to know (ScatterKit's 20 floats).

## A tree's foot is this much of its height below the ground, and a boulder or
## a log this much, but none so deep that its top is lower than LEAST_TOP, m.
const TREE_SUNK: float = 0.01
const STONE_SUNK: float = 0.14
const LEAST_TOP: float = 0.55
## How far a boulder is turned with the slope it lies on: 0 stays upright.
const WITH_SLOPE: float = 0.6
## Things are turned at random but for these. The own +x of one is the side it
## leans to or was thrown to: that stays within so many radians of the wind.
const BLOWN: Array[StringName] = [
	&"tree_leaning", &"log_rooted", &"swathe", &"trodden", &"tall_grass",
]
const LEAN_SWING: float = 0.4
## And of this one it is where its beds go down (SceneryRules.beds_toward).
const BEDDED: StringName = &"boulder_outcrop"
## What lies along the ground.
const LYING: Array[StringName] = [&"log_long", &"log_broken", &"log_rooted"]
## Tilting carries a top this far to the side, as a share of its height.
const SWAY: Dictionary[StringName, float] = {
	ScatterKit.TREES: 0.13, ScatterKit.BOULDERS: 0.35, ScatterKit.STUMPS: 0.35,
	ScatterKit.WALLS: 0.15,
}
## How light one is beside the next, and how much warmer or cooler.
const LIGHTEST: float = 1.12
const DARKEST: float = 0.8
const HUE: float = 0.05
const LEAST_BURN: float = 0.55
const MOST_BARE: float = 0.6

static var _known: Dictionary[StringName, Array] = {}


## Where it is solid in that size: shared, not to be changed.
static func solids_of(figure: StringName, size: int) -> Array[ScenerySolid]:
	return _of(figure, size)[0]


## How high its solid top is over its foot, m; 0 for what is only drawn.
static func top_of(figure: StringName, size: int) -> float:
	return _of(figure, size)[1]


## Nothing of it is further than this from its foot across the ground, however
## it is turned and tilted, m.
static func reach_of(figure: StringName, size: int) -> float:
	return _of(figure, size)[2]


## Puts `figure` down at (x, z), `ground` m high there. `turned` is the way its
## own x points, seen from above, before it leans; of any length but 0.
static func put(
	cell: SceneryCell, plan: SceneryPlan, figure: StringName, size: int, at: Vector3,
	turned: Vector2, draw: RandomNumberGenerator
) -> void:
	var layer: StringName = ScatterKit.layer_of(figure)
	var up: Vector3 = Vector3.UP
	var top: float = top_of(figure, size)
	var sunk: float = 0.0
	if layer == ScatterKit.TREES:
		var lean: float = draw.randf_range(plan.rules.lean_least, plan.rules.lean_most)
		var wind: Vector2 = plan.wind * SceneryRules.rise_at(lean)
		up = Vector3(wind.x, 1.0, wind.y).normalized()
		sunk = top * TREE_SUNK
	elif layer == ScatterKit.BOULDERS or LYING.has(figure):
		var share: float = 1.0 if LYING.has(figure) else WITH_SLOPE
		up = Vector3.UP.lerp(plan.ground.ground_normal(at.x, at.z), share).normalized()
		up = _no_flatter(up, LEAST_TOP / top)
		sunk = clampf(top * up.y - LEAST_TOP, 0.0, top * STONE_SUNK)
	var basis: Basis = upright(up, turned)
	add(cell, figure, size, Transform3D(basis, at + Vector3.DOWN * sunk), look(draw))


## `up`, tilted no further than that its y is `least`: something low would lie
## so flat that nobody could tell whether it is in the way.
static func _no_flatter(up: Vector3, least: float) -> Vector3:
	if up.y >= least or least >= 1.0:
		return up if least < 1.0 else Vector3.UP
	var aside: Vector2 = Vector2(up.x, up.z).normalized() * sqrt(1.0 - least * least)
	return Vector3(aside.x, least, aside.y)


## A frame whose y is `up` and whose x points along `turned` as seen from
## above.
static func upright(up: Vector3, turned: Vector2) -> Basis:
	var along: Vector3 = Vector3(turned.x, -(up.x * turned.x + up.z * turned.y) / up.y, turned.y)
	along = along.normalized()
	return Basis(along, up, along.cross(up))


## Puts it down just so. `tint` is as look() gives it.
static func add(
	cell: SceneryCell, figure: StringName, size: int, frame: Transform3D, tint: Vector3
) -> void:
	for solid: ScenerySolid in solids_of(figure, size):
		cell.add_solid(solid.moved(frame))
	if not cell.scatter.has(figure):
		cell.scatter[figure] = PackedFloat32Array()
	var scale: float = ScatterKit.scale_of(figure, size)
	write(cell.scatter[figure], frame.basis * scale, frame.origin, tint)


## What sets one apart from the next, drawn by chance: how light it is, how
## burnt, and a number of its own.
static func look(draw: RandomNumberGenerator) -> Vector3:
	return Vector3(
		draw.randf_range(DARKEST, LIGHTEST), draw.randf_range(LEAST_BURN, 1.0), draw.randf()
	)


## Adds one instance to `out`, as ScatterKit describes it.
static func write(
	out: PackedFloat32Array, basis: Basis, origin: Vector3, tint: Vector3
) -> void:
	var warm: float = (tint.z - 0.5) * HUE
	# One by one: a list of them would be made and thrown away for every plant.
	var at: int = out.size()
	out.resize(at + ScatterKit.FLOATS_EACH)
	out[at] = basis.x.x
	out[at + 1] = basis.y.x
	out[at + 2] = basis.z.x
	out[at + 3] = origin.x
	out[at + 4] = basis.x.y
	out[at + 5] = basis.y.y
	out[at + 6] = basis.z.y
	out[at + 7] = origin.y
	out[at + 8] = basis.x.z
	out[at + 9] = basis.y.z
	out[at + 10] = basis.z.z
	out[at + 11] = origin.z
	out[at + 12] = tint.x + warm
	out[at + 13] = tint.x
	out[at + 14] = tint.x - warm
	out[at + 15] = tint.y
	out[at + 16] = (1.0 - tint.y) * MOST_BARE
	out[at + 17] = tint.z
	out[at + 18] = 0.0
	out[at + 19] = 0.0


## Its solids, its top and its reach in that size.
static func _of(figure: StringName, size: int) -> Array:
	if not _known.has(figure):
		var sizes: Array = [[]]
		for each: int in range(1, ScatterKit.SIZES + 1):
			var solids: Array[ScenerySolid] = ScatterKit.solids(figure, each)
			var top: float = 0.0
			for solid: ScenerySolid in solids:
				top = maxf(top, solid.at.origin.y + solid.half.y)
			var sway: float = SWAY.get(ScatterKit.layer_of(figure), 0.0)
			sizes.append([solids, top, ScatterKit.radius(figure, each) + top * sway])
		_known[figure] = sizes
	return _known[figure][size]
