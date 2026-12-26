class_name YardGreybox
extends RefCounted
## Where the works yard (yard_plan.tres) is solid, worked out from its numbers
## alone: walls, piers, blocks, the legs of the plant. It stands in for the
## kit's own solids while the yard's scene has none, so that a change of the
## plan can be tried before anything of it is drawn.
##
## What a recipe's boxes are here is also what the plan was proved with: a
## recipe whose own solids stand elsewhere has to pass the same tests.

const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const METAL: SurfaceMaterial = preload("res://src/world/surfaces/metal.tres")
const TILE: SurfaceMaterial = preload("res://src/world/surfaces/tile.tres")
## What is lower than this is drawn and not solid, m.
const LEAST_SOLID: float = 0.5
## What an animal walks up without going round (NavBakeSettings), m.
const STEP: float = 0.2
## One course of a stepped gable, m.
const COURSE: float = 0.8
## Upright boxes of each recipe in its own frame: the middle of the foot, the
## size, turned by (degrees), of.
static var UPRIGHT: Dictionary[StringName, Array] = {
	&"hand_cart": [[Vector3.ZERO, Vector3(1.3, 1.18, 2.2), 0.0, WOOD]],
	&"water_tank": [
		[Vector3(-2.1, 0.0, -2.1), Vector3(0.36, 8.0, 0.36), 0.0, WOOD],
		[Vector3(2.1, 0.0, -2.1), Vector3(0.36, 8.0, 0.36), 0.0, WOOD],
		[Vector3(-2.1, 0.0, 2.1), Vector3(0.36, 8.0, 0.36), 0.0, WOOD],
		[Vector3(2.1, 0.0, 2.1), Vector3(0.36, 8.0, 0.36), 0.0, WOOD],
		[Vector3(0.0, 8.1, 0.0), Vector3(5.4, 2.9, 4.8), 0.0, METAL],
		[Vector3(5.8, 0.0, 1.0), Vector3(2.4, 0.6, 0.8), 0.0, STONE],
	],
	&"oil_drums": [[Vector3(0.5, 0.0, 0.5), Vector3(2.3, 0.9, 1.6), 0.0, METAL]],
	&"weighbridge": [[Vector3(0.0, 0.0, 4.6), Vector3(0.3, 1.0, 0.3), 0.0, METAL]],
	&"baulk_rack": [[Vector3.ZERO, Vector3(5.0, 0.95, 1.7), 0.0, WOOD]],
	&"tile_stack": [
		[Vector3(0.0, 0.0, -1.3), Vector3(1.2, 0.9, 2.6), 0.0, TILE],
		[Vector3(0.0, 0.0, 1.9), Vector3(1.2, 0.6, 2.2), 0.0, TILE],
	],
	&"stone_derrick": [[Vector3(3.4, 0.0, 3.2), Vector3(4.0, 0.7, 0.5), 38.0, WOOD]],
	&"sheerlegs": [
		[Vector3.ZERO, Vector3(1.8, 0.9, 1.1), 10.0, STONE],
		[Vector3(3.8, 0.0, -1.6), Vector3(2.4, 0.9, 1.2), -8.0, STONE],
		[Vector3(-3.9, 0.0, 1.4), Vector3(2.2, 0.9, 1.2), 14.0, STONE],
	],
	&"kerb_stock": [[Vector3.ZERO, Vector3(2.6, 0.55, 3.9), 0.0, STONE]],
	&"banker_row": [
		[Vector3(1.0, 0.0, -2.0), Vector3(1.5, 0.8, 0.9), 0.0, STONE],
		[Vector3(-2.4, 0.0, 0.4), Vector3(1.5, 0.8, 0.9), 20.0, STONE],
		[Vector3(1.6, 0.0, 1.8), Vector3(1.5, 0.8, 0.9), 40.0, STONE],
	],
	&"weathering_rack": [
		[Vector3(-6.0, 0.0, 2.4), Vector3(2.4, 0.9, 1.3), 0.0, STONE],
		[Vector3(4.0, 0.0, 2.6), Vector3(2.4, 0.9, 1.3), 0.0, STONE],
	],
	&"cart_stand": [
		[Vector3.ZERO, Vector3(1.3, 1.18, 2.2), 0.0, WOOD],
		[Vector3(4.0, 0.0, 1.5), Vector3(1.3, 1.18, 2.2), -30.0, WOOD],
	],
}
## Timbers of each recipe in its own frame: from, to, how thick, m.
static var TIMBERS: Dictionary[StringName, Array] = {
	&"stone_derrick": [
		[Vector3.ZERO, Vector3(0.0, 13.0, 0.0), 0.5],
		[Vector3(2.2, 0.0, 3.9), Vector3(0.0, 12.5, 0.0), 0.22],
		[Vector3(2.3, 0.0, -3.8), Vector3(0.0, 12.5, 0.0), 0.22],
		[Vector3(-4.5, 0.0, -0.1), Vector3(0.0, 12.5, 0.0), 0.22],
	],
	&"loading_gantry": [
		[Vector3(-6.5, 0.0, -2.57), Vector3(-6.5, 9.4, -0.8), 0.42],
		[Vector3(-6.5, 0.0, 2.57), Vector3(-6.5, 9.4, 0.8), 0.42],
		[Vector3(6.5, 0.0, -2.57), Vector3(6.5, 9.4, -0.8), 0.42],
		[Vector3(6.5, 0.0, 2.57), Vector3(6.5, 9.4, 0.8), 0.42],
		[Vector3(-7.3, 9.5, 0.0), Vector3(7.3, 9.5, 0.0), 0.5],
	],
	&"sheerlegs": [
		[Vector3(0.6, 0.0, 1.7), Vector3(0.0, 6.4, 0.0), 0.24],
		[Vector3(1.2, 0.0, -1.4), Vector3(0.0, 6.4, 0.0), 0.24],
		[Vector3(-1.8, 0.0, -0.3), Vector3(0.0, 6.4, 0.0), 0.24],
	],
}


## Every solid of `plan`, in its own frame, on level ground at 0.
static func solids(plan: SceneryArrangement) -> Array[ScenerySolid]:
	var all: Array[ScenerySolid] = []
	for entry: SceneryEntry in plan.entries:
		for solid: ScenerySolid in _of_entry(entry):
			all.append(solid.moved(entry.frame_on(0.0)))
	return all


static func _of_entry(entry: SceneryEntry) -> Array[ScenerySolid]:
	if entry.building != null:
		return _of_building(entry.building)
	if not SceneryRecipes.kinds().has(entry.kind):
		return [_box(Vector3.ZERO, entry.size, 0.0, STONE)]
	var all: Array[ScenerySolid] = []
	for box: Array in UPRIGHT.get(entry.kind, []):
		all.append(_box(box[0], box[1], box[2], box[3]))
	for timber: Array in TIMBERS.get(entry.kind, []):
		all.append(_timber(timber[0], timber[1], timber[2]))
	if entry.kind == &"spoil_tip":
		all.append_array(_mound(Vector3.ZERO, 6.4, 12))
		all.append_array(_mound(Vector3(8.6, 0.0, 6.0), 4.6, 8))
		all.append_array(_mound(Vector3(-8.6, 0.0, 6.6), 4.0, 7))
	return all


static func _box(foot: Vector3, size: Vector3, yaw_deg: float, of: SurfaceMaterial) -> ScenerySolid:
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	return ScenerySolid.make(
		Transform3D(turn, foot + Vector3.UP * size.y * 0.5), size * 0.5, of
	)


static func _timber(from: Vector3, to: Vector3, thick: float) -> ScenerySolid:
	var along: Vector3 = (to - from).normalized()
	var side: Vector3 = Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK
	var out: Vector3 = side.cross(along).normalized()
	var turn: Basis = Basis(along.cross(out), along, out).orthonormalized()
	return ScenerySolid.make(
		Transform3D(turn, (from + to) * 0.5), Vector3(thick, from.distance_to(to), thick) * 0.5, WOOD
	)


## A heap that is walked up from every side, by animals too: `steps` boxes on
## one another, each STEP higher than the last, the lowest reaching `reach` m.
static func _mound(middle: Vector3, reach: float, steps: int) -> Array[ScenerySolid]:
	var all: Array[ScenerySolid] = []
	for index: int in steps:
		var top: float = STEP * (index + 1)
		var across: float = 2.0 * reach * (1.0 - float(index) / (steps + 1))
		all.append(_box(middle, Vector3(across, top, across * 0.86), 0.0, STONE))
	return all


static func _of_building(spec: BuildingSpec) -> Array[ScenerySolid]:
	var all: Array[ScenerySolid] = []
	for side: int in 4:
		all.append_array(_wall(spec, side))
	if spec.gable_height > spec.wall_height:
		all.append_array(_gable(spec, 0, spec.gable_left.x))
		all.append_array(_gable(spec, 1, spec.gable_left.y))
	return all


## One wall in the building's frame, cut at its openings.
static func _wall(spec: BuildingSpec, side: int) -> Array[ScenerySolid]:
	var tops: Vector2 = Vector2.ONE * spec.wall_height
	if not spec.wall_tops.is_empty():
		tops = spec.wall_tops[side]
	var length: float = spec.footprint.x if side % 2 == 0 else spec.footprint.y
	# The other two run between those along x.
	var first: float = 0.0 if side % 2 == 0 else spec.wall_thickness
	var cuts: Array[float] = [first, length - first]
	var ways: Array[BuildingOpening] = []
	for way: BuildingOpening in spec.openings:
		if way.side == side:
			ways.append(way)
			cuts.append(clampf(way.from, first, length - first))
			cuts.append(clampf(way.to, first, length - first))
	cuts.sort()
	var all: Array[ScenerySolid] = []
	for index: int in cuts.size() - 1:
		var from: float = cuts[index]
		var to: float = cuts[index + 1]
		var top: float = minf(
			lerpf(tops.x, tops.y, from / length), lerpf(tops.x, tops.y, to / length)
		)
		if to - from < 0.01 or top < LEAST_SOLID:
			continue
		var bottoms: Array[Vector2] = [Vector2(0.0, top)]
		for way: BuildingOpening in ways:
			if way.from <= from + 0.001 and way.to >= to - 0.001:
				bottoms = [Vector2(0.0, way.sill), Vector2(minf(way.head, top), top)]
		for span: Vector2 in bottoms:
			if span.y - span.x > 0.01 and span.y >= LEAST_SOLID:
				all.append(_length_of_wall(spec, side, Vector2(from, to), span))
	return all


static func _length_of_wall(
	spec: BuildingSpec, side: int, along: Vector2, up: Vector2
) -> ScenerySolid:
	var size: Vector3 = Vector3(along.y - along.x, up.y - up.x, spec.wall_thickness)
	var middle: float = (along.x + along.y) * 0.5
	var out: Vector2 = (spec.footprint - Vector2.ONE * spec.wall_thickness) * 0.5
	var foot: Vector3 = Vector3(middle - spec.footprint.x * 0.5, up.x, out.y * (side - 1))
	if side % 2 == 1:
		foot = Vector3(out.x * (2 - side), up.x, middle - spec.footprint.y * 0.5)
	return _box(foot, size, 0.0 if side % 2 == 0 else 90.0, _made_of(spec))


static func _gable(spec: BuildingSpec, end: int, left: float) -> Array[ScenerySolid]:
	var all: Array[ScenerySolid] = []
	var is_along_x: bool = spec.ridge == BuildingSpec.Ridge.ALONG_X
	var span: float = spec.footprint.y if is_along_x else spec.footprint.x
	var out: float = (
		(spec.footprint.x if is_along_x else spec.footprint.y) - spec.wall_thickness
	) * 0.5 * (end * 2 - 1)
	var rise: float = spec.gable_height - spec.wall_height
	var at: float = 0.0
	while at < rise * left - 0.01:
		var width: float = span * (1.0 - (at + COURSE * 0.5) / rise)
		var foot: Vector3 = Vector3(out, spec.wall_height + at, 0.0)
		if not is_along_x:
			foot = Vector3(0.0, spec.wall_height + at, out)
		var size: Vector3 = Vector3(maxf(width, 0.5), COURSE, spec.wall_thickness)
		all.append(_box(foot, size, 90.0 if is_along_x else 0.0, _made_of(spec)))
		at += COURSE
	return all


static func _made_of(spec: BuildingSpec) -> SurfaceMaterial:
	return METAL if spec.material == SceneryMaterials.IRON else STONE
