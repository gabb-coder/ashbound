class_name SceneryLaidOut
extends RefCounted
## What a world has whatever chance does with its open land: the ring of
## places round the yard, the shelter belts, and what its layout has put down
## by hand. Sorted by chunk. Comes before everything else, which keeps out of
## its way.
##
## The plan keeps this, so this does not keep the plan: it is handed in.

const SALT: int = 8191
## Rows of trees in a belt, and how far a tree stands out of its row, as a
## share of the belt's width and of the way from tree to tree.
const ROWS: int = 2
const OUT_OF_ROW: float = 0.2
const GROVE_SALT: int = 9973
## So many spots are tried for each tree of a grove.
const GROVE_TRIES: int = 12

var ring: Array[SceneryTract] = []
## Places put down by hand that lie wholly in one chunk.
var fixed_sites: Array[ScenerySite] = []

var _rules: SceneryRules
## What was put down by hand and is no such place, canonical, for every chunk
## any of it touches.
var _pieces: Dictionary[Vector2i, Array] = {}
## Trees of belts and groves: figure, size, x and z, and the seed of the rest.
var _trees: Dictionary[Vector2i, Array] = {}
var _next: int = 0


func _init(plan: SceneryPlan) -> void:
	_rules = plan.rules
	if plan.layout == null:
		return
	_take_fixed(plan)
	_lay_belts(plan)
	for index: int in plan.layout.groves.size():
		_plant(plan.layout.groves[index], index, plan.ground.ground_seed)
	var kinds: Array[StringName] = plan.layout.ring_kinds
	if kinds.is_empty():
		return
	var first: int = posmod(hash(Vector2i(plan.ground.ground_seed, SALT)), kinds.size())
	for index: int in plan.layout.ring_boxes.size():
		ring.append(SceneryTract.new(
			plan, Vector2i(index, 0), kinds[(first + index) % kinds.size()],
			plan.layout.ring_boxes[index], INF, true
		))


## Does one small piece of the work. Returns whether that was the last.
func step(plan: SceneryPlan) -> bool:
	if _next < ring.size() and ring[_next].step(plan):
		_next += 1
	return is_done()


func is_done() -> bool:
	return _next >= ring.size()


## Whether a place of `kind` that chance puts at `at` would be too near one of
## these: any, or one of the same kind nearer than `apart` m.
func is_near_place(at: Vector2, kind: StringName, apart: float) -> bool:
	for tract: SceneryTract in ring:
		if tract.site != null and _is_near(tract.site, at, kind, apart):
			return true
	for site: ScenerySite in fixed_sites:
		if _is_near(site, at, kind, apart):
			return true
	return false


func pieces_in(coord: Vector2i) -> Array:
	return _pieces.get(coord, [])


## The trees of belts and groves in chunk `coord`: of each its figure, its
## size, where (x and z) and a seed.
func trees_in(coord: Vector2i) -> Array:
	return _trees.get(coord, [])


func _is_near(site: ScenerySite, at: Vector2, kind: StringName, apart: float) -> bool:
	var away: float = at.distance_to(Vector2(site.at.origin.x, site.at.origin.z))
	if site.kind == kind and away < apart:
		return true
	if SceneryRecipes.HILL_KINDS.has(site.kind):
		return away < _rules.clear_of_places
	return away < site.radius + SceneryRecipes.radius(kind)


func _take_fixed(plan: SceneryPlan) -> void:
	if plan.layout.fixed == null:
		return
	for entry: SceneryEntry in plan.layout.fixed.entries:
		var height: float = plan.ground.ground_height(entry.at.x, entry.at.z)
		if entry.building == null and SceneryRecipes.kinds().has(entry.kind):
			var site: ScenerySite = _site_of(entry, height, plan.ground)
			if site != null:
				fixed_sites.append(site)
				continue
		for piece: SceneryPiece in entry.pieces(height):
			var foot: Vector3 = piece.at.origin
			var reach: Vector2 = Vector2.ONE * SceneryKit.radius(piece)
			_note(_pieces, Rect2(Vector2(foot.x, foot.z) - reach, reach * 2.0), piece)


## `entry` as a place, or null if it would reach out of its chunk.
func _site_of(
	entry: SceneryEntry, height: float, ground: TerrainGenerator
) -> ScenerySite:
	var site: ScenerySite = ScenerySite.new()
	site.kind = entry.kind
	site.from_seed = entry.from_seed
	site.is_old = entry.is_old
	site.at = entry.frame_on(height)
	site.radius = SceneryRecipes.radius(entry.kind)
	site.coord = TerrainSettings.chunk_at(entry.at.x, entry.at.z)
	site.ground = ground
	var middle: Vector2 = Vector2(entry.at.x, entry.at.z)
	var chunk: Rect2 = SceneryPlan.chunk_area(site.coord).grow(-site.radius)
	return site if chunk.has_point(middle) else null


func _lay_belts(plan: SceneryPlan) -> void:
	var layout: SceneryLayout = plan.layout
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	for number: int in layout.belts.size():
		var belt: Rect2 = layout.belts[number]
		var is_along_x: bool = belt.size.x > belt.size.y
		var length: float = maxf(belt.size.x, belt.size.y)
		for index: int in floori(length / layout.belt_spacing) * ROWS:
			draw.seed = hash([plan.ground.ground_seed, SALT, number, index])
			var is_gone: bool = draw.randf() < layout.belt_gaps
			var along: float = floorf(index / float(ROWS)) + 0.5 + (index % ROWS) * 0.5
			along += draw.randf_range(-OUT_OF_ROW, OUT_OF_ROW)
			var across: float = (index % ROWS + 0.5) / ROWS
			across += draw.randf_range(-OUT_OF_ROW, OUT_OF_ROW)
			var share: Vector2 = Vector2(along * layout.belt_spacing / length, across)
			var at: Vector2 = belt.position + belt.size * (
				share if is_along_x else Vector2(share.y, share.x)
			)
			var figure: StringName = layout.belt_figures[draw.randi() % layout.belt_figures.size()]
			var size: int = draw.randi_range(layout.belt_smallest, layout.belt_largest)
			if not is_gone:
				_note_tree(figure, size, at, draw.randi())


func _plant(grove: SceneryGrove, number: int, ground_seed: int) -> void:
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	var turn: float = snappedf(deg_to_rad(grove.yaw_deg), 0.001)
	var along: Vector2 = Vector2(snappedf(cos(turn), 0.0001), snappedf(-sin(turn), 0.0001))
	var stood: PackedVector2Array = PackedVector2Array()
	for index: int in grove.count * GROVE_TRIES:
		draw.seed = hash([ground_seed, GROVE_SALT, number, index])
		var off: Vector2 = Vector2(draw.randf_range(-1.0, 1.0), draw.randf_range(-1.0, 1.0))
		var figure: StringName = grove.figures[draw.randi() % grove.figures.size()]
		var size: int = draw.randi_range(grove.smallest, grove.largest)
		var at: Vector2 = grove.middle + along * off.x * grove.half.x
		at += Vector2(-along.y, along.x) * off.y * grove.half.y
		var is_free: bool = off.length_squared() <= 1.0
		for other: Vector2 in stood:
			is_free = is_free and at.distance_squared_to(other) >= grove.apart * grove.apart
		if is_free and stood.size() < grove.count:
			stood.append(at)
			_note_tree(figure, size, at, draw.randi())


func _note_tree(figure: StringName, size: int, at: Vector2, from_seed: int) -> void:
	_note(_trees, Rect2(at, Vector2.ZERO), [figure, size, at, from_seed])


static func _note(by_chunk: Dictionary[Vector2i, Array], area: Rect2, what: Variant) -> void:
	var low: Vector2i = TerrainSettings.chunk_at(area.position.x, area.position.y)
	var high: Vector2i = TerrainSettings.chunk_at(area.end.x, area.end.y)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			by_chunk.get_or_add(Vector2i(x, z), []).append(what)
