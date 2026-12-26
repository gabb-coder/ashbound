class_name ScenerySight
extends RefCounted
## What somebody who stands in the open land really sees of what was built
## there, over the ground between: height against height, no physics. Woods and
## other houses that stand in the way are not asked about.

## A thing is as large as a building from this height on, m.
const BUILDING: float = 3.0
const EYE: float = 1.65
## Nobody is asked to make something out from further off, m.
const FAR: float = 300.0
## Of something further off than this to be seen there must show at least 1.5 m
## over the ground before it, and at least 8 pixels of 720 with the game's
## lens: so high at one metre off, m.
const LEAST_SHOWN: float = 1.5
const LEAST_SLOPE: float = 0.0171
## The same for something one can tell what it is: 25 pixels.
const READABLE_SLOPE: float = 0.0533
const STEP: float = 4.0
## A tower of a ropeway and the like, whatever its height, reaches this far
## out, m: it is seen, but is no place.
const POST: float = 2.0
const QUARTERS: int = 4
## Places that are not as large as a building, whatever stands in them.
const SMALL: Array[StringName] = [
	&"dead_giant", &"cairn", &"peat_cutting", &"charcoal_clamp", &"supply_drop", &"cart_wreck",
	&"field_gate", &"fallen_trunk", &"boulder_trio", &"wall_end", &"cart_wheel", &"stump_group",
]
const TREES: Array[StringName] = [&"snag", &"fruit_tree", &"trunk_down"]
## Two pieces of a line nearer to each other than this are one thing, m.
const SAME_WITHIN: float = 12.0

var plan: SceneryPlan
## What there has to show of a thing for it to be seen.
var least_slope: float = LEAST_SLOPE
## By chunk: for each thing there its middle (x, z), its top (y) and how far
## it reaches (w).
var _known: Dictionary[Vector2i, PackedVector4Array] = {}


func _init(of_plan: SceneryPlan) -> void:
	plan = of_plan


## The things as large as a building that are seen from `at`: as `_known`.
func seen_from(at: Vector2) -> PackedVector4Array:
	var eye: float = plan.ground.ground_height(at.x, at.y) + EYE
	var seen: PackedVector4Array = PackedVector4Array()
	var low: Vector2i = TerrainSettings.chunk_at(at.x - FAR, at.y - FAR)
	var high: Vector2i = TerrainSettings.chunk_at(at.x + FAR, at.y + FAR)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			for thing: Vector4 in things_in(Vector2i(x, z)):
				if shown_of(at, eye, thing) >= least_slope:
					seen.append(thing)
	return seen


## In how many of the four quarters round `at` there is a place to be seen:
## north, east, south and west, each a quarter of a turn wide.
func quarters_from(at: Vector2) -> int:
	var found: Dictionary[int, bool] = {}
	for thing: Vector4 in seen_from(at):
		if thing.w > POST:
			found[quarter_of(Vector2(thing.x, thing.z) - at)] = true
	return found.size()


static func quarter_of(way: Vector2) -> int:
	return posmod(roundi(way.angle() / (TAU / QUARTERS)), QUARTERS)


## How much of `thing` shows over the ground before it, as a slope: so high at
## one metre off, m; 0 where too little does.
func shown_of(at: Vector2, eye: float, thing: Vector4) -> float:
	var to: Vector2 = Vector2(thing.x, thing.z)
	var away: float = maxf(at.distance_to(to), 1.0)
	if away > FAR:
		return 0.0
	var skyline: float = -INF
	var off: float = STEP
	while off < away - thing.w * 0.5:
		var on: Vector2 = at.move_toward(to, off)
		skyline = maxf(skyline, (plan.ground.ground_height(on.x, on.y) - eye) / off)
		off += STEP
	var foot: float = (plan.ground.ground_height(to.x, to.y) - eye) / away
	var shown: float = (thing.y - eye) / away - maxf(skyline, foot)
	return shown if shown * away >= LEAST_SHOWN else 0.0


func things_in(coord: Vector2i) -> PackedVector4Array:
	if not _known.has(coord):
		_known[coord] = _find_in(plan.cell(coord))
	return _known[coord]


func _find_in(cell: SceneryCell) -> PackedVector4Array:
	var found: PackedVector4Array = PackedVector4Array()
	for site: ScenerySite in cell.sites:
		if SMALL.has(site.kind):
			continue
		var top: float = -INF
		for piece: SceneryPiece in SceneryRecipes.make(site.kind, site.from_seed):
			top = maxf(top, _top_of(piece))
		if top >= BUILDING:
			var foot: Vector3 = site.at.origin
			found.append(Vector4(foot.x, foot.y + top, foot.z, site.radius))
	var first_line: int = found.size()
	for piece: SceneryPiece in cell.lines + cell.pieces:
		var foot: Vector3 = piece.at.origin
		var top: float = _top_of(piece)
		if top - plan.ground.ground_height(foot.x, foot.z) < BUILDING:
			continue
		var is_new: bool = true
		for index: int in range(first_line, found.size()):
			var other: Vector4 = found[index]
			if Vector2(other.x - foot.x, other.z - foot.z).length() < SAME_WITHIN:
				found[index].y = maxf(other.y, top)
				is_new = false
				break
		if is_new:
			found.append(Vector4(foot.x, top, foot.z, POST))
	return found


static func _top_of(piece: SceneryPiece) -> float:
	var top: float = -INF
	if TREES.has(piece.module):
		return top
	for solid: ScenerySolid in SceneryKit.solids(piece):
		top = maxf(top, solid.at.origin.y + SceneryPlacing.extent(solid).y)
	return top
