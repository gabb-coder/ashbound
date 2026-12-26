class_name SceneryPlan
extends RefCounted
## What stands where in one world: a pure function of its ground, the rules and
## the layout. Every peer works it out for itself and nothing of it is sent, so
## the same place gives the same answer whatever was asked for before it.
##
## A chunk depends on the square of the land it is in and on those round that
## (SceneryTract), whose field walls lead over, on what the whole world has
## (SceneryLaidOut, SceneryClearing), and never on another chunk.
##
## All coordinates are canonical. ChunkManager owns the one of the world there
## is now (ChunkManager.scenery); whoever draws it asks the same one.

## Raised with every change to what it answers for the same seed: two peers
## with different ones do not walk through the same world.
const VERSION: int = 6
## What site_of() answers for a square that has none.
const NO_SITE: Vector2i = Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
## So many chunks are remembered at least, and never more than twice as many.
const REMEMBERED: int = 512
## The same for the squares of the land. An eye that looks for places as far
## as the skyline goes asks for some 1300.
const TRACTS_REMEMBERED: int = 1536
const SALT: int = 5381

var ground: TerrainGenerator
## Null: nothing stands anywhere.
var rules: SceneryRules
var layout: SceneryLayout
## Which way the wind blows, a unit vector (x, z).
var wind: Vector2 = Vector2.RIGHT
## The worn ways of the open land.
var worn: WornGround
var clearing: SceneryClearing
## The ropeways and tramways that cross it.
var lines: SceneryLines
var laid_out: SceneryLaidOut
## What its places are made up of, as far as anybody has asked.
var pieces: KnownPieces = KnownPieces.new()
## SceneryRules.outbuildings and .hillside_kinds, as far as this world has them.
var outbuildings: Array[StringName] = []
var hillside_kinds: Array[StringName] = []
## One for each of SceneryRules.scatter.
var fields: Array[SceneryField] = []
## Chunks that are not forgotten while they are in here, however many others
## are asked for: whoever needs them at a moment's notice puts them in
## (LandAhead).
var kept: Dictionary[Vector2i, SceneryCell] = {}

var _order: Array[StringName] = []
## Which end of the list of kinds it begins at, and how the squares are
## numbered: turned over or not.
var _first: int = 0
var _is_mirrored: bool = false
var _is_turned: bool = false
var _tracts: Dictionary[Vector2i, SceneryTract] = {}
var _older_tracts: Dictionary[Vector2i, SceneryTract] = {}
var _cells: Dictionary[Vector2i, SceneryCell] = {}
## Those remembered longer, let go of all at once when there are enough new.
var _older: Dictionary[Vector2i, SceneryCell] = {}
## The question plan_sites() is at work on (x, z and reach), and the squares
## that are still to be planned for it.
var _asked: Vector3 = Vector3.INF
var _wanted: Array[Vector2i] = []


func _init(
	of_ground: TerrainGenerator, by_rules: SceneryRules, in_layout: SceneryLayout
) -> void:
	ground = of_ground
	rules = by_rules
	layout = in_layout
	if rules == null:
		return
	wind = rules.wind_toward.normalized()
	_order = rules.order_in(layout)
	outbuildings = rules.allowed_in(layout, rules.outbuildings)
	hillside_kinds = rules.allowed_in(layout, rules.hillside_kinds)
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = hash(Vector2i(ground.ground_seed, SALT))
	_first = draw.randi() % maxi(_order.size(), 1)
	_is_mirrored = draw.randf() < 0.5
	_is_turned = draw.randf() < 0.5
	worn = rules.worn_on(ground)
	clearing = SceneryClearing.new(ground, rules, layout, worn)
	for rule: SceneryScatterRule in rules.scatter:
		fields.append(SceneryField.new(rule, self))
	lines = SceneryLines.new(ground, clearing, layout, rules.lines)
	laid_out = SceneryLaidOut.new(self)


## The work of planning chunk `coord`: done at once when it is known already.
func plan_cell(coord: Vector2i) -> SceneryJob:
	if has_cell(coord):
		return SceneryJob.new(cell(coord))
	if is_bare(coord):
		return SceneryJob.new(remember(SceneryPlacing.new(self, coord).cell))
	return SceneryCellJob.new(self, coord)


## The scenery of chunk `coord`, now. Empty on the pad, whose scenery is part
## of the level.
func cell(coord: Vector2i) -> SceneryCell:
	if _cells.has(coord):
		return _cells[coord]
	if kept.has(coord):
		return kept[coord]
	if _older.has(coord):
		return remember(_older[coord])
	var job: SceneryJob = plan_cell(coord)
	job.finish()
	return job.get_cell()


## Whether cell() has the answer for `coord` without any work.
func has_cell(coord: Vector2i) -> bool:
	return _cells.has(coord) or _older.has(coord) or kept.has(coord)


## Whether nothing solid can be in `coord` that is not part of a level: on the
## pad, on the wall round the world and beyond it, and where there are no rules.
func is_bare(coord: Vector2i) -> bool:
	if rules == null or ground.settings.is_pad(coord):
		return true
	var middle: Vector2 = (Vector2(coord) + Vector2.ONE * 0.5) * TerrainSettings.CHUNK_SIZE
	return middle.length() > ground.settings.rim_start


## Takes a finished cell in, for the next who asks. Returns it.
func remember(made: SceneryCell) -> SceneryCell:
	if _cells.size() >= REMEMBERED and not _cells.has(made.coord):
		_older = _cells
		_cells = {}
	_cells[made.coord] = made
	return made


## The chunk the place of `square` stands in (SceneryRules.square_chunks to a
## side), or NO_SITE.
func site_of(square: Vector2i) -> Vector2i:
	if rules == null:
		return NO_SITE
	# The places round the yard come first: no other keeps too near to them.
	while not laid_out.is_done():
		laid_out.step(self)
	var tract: SceneryTract = tract_of(square)
	tract.find_spot(self)
	return tract.site.coord if tract.site != null else NO_SITE


## Every place of the open land whose middle is within `reach` m of `at` (x
## and z), without planning the chunks they stand in. The smallest ones, which
## only a planned chunk knows (SceneryCell.sites), are not among them.
func sites_within(at: Vector2, reach: float) -> Array[ScenerySite]:
	while not plan_sites(at, reach):
		pass
	var found: Array[ScenerySite] = []
	if rules == null:
		return found
	var known: Array[ScenerySite] = laid_out.fixed_sites.duplicate()
	for tract: SceneryTract in laid_out.ring:
		known.append(tract.site)
	for square: Vector2i in _squares_round(at, reach):
		var tract: SceneryTract = tract_of(square)
		tract.find_spot(self)
		known.append(tract.site)
	for site: ScenerySite in known:
		if site != null and at.distance_to(Vector2(site.at.origin.x, site.at.origin.z)) <= reach:
			found.append(site)
	return found


## Does one small piece of the work that sites_within() of the same place
## needs. Returns whether that was the last: from then on it answers at once.
func plan_sites(at: Vector2, reach: float) -> bool:
	if rules == null:
		return true
	if not laid_out.is_done():
		laid_out.step(self)
		return false
	if _asked != Vector3(at.x, at.y, reach):
		_asked = Vector3(at.x, at.y, reach)
		_wanted = _squares_round(at, reach)
	while not _wanted.is_empty():
		var tract: SceneryTract = tract_of(_wanted[-1])
		if not tract.has_spot():
			tract.step(self)
			return false
		_wanted.pop_back()
	return true


## What stands or lies about in chunk `coord` of one of ScatterKit.layers():
## for each figure ScatterKit.FLOATS_EACH floats an instance, as ScatterKit
## describes. The solid ones are in the cell's boxes too. All of it at once:
## plan_scatter() does the same in small pieces.
func scatter(coord: Vector2i, layer: StringName) -> Dictionary[StringName, PackedFloat32Array]:
	var job: ScatterJob = plan_scatter(coord, layer)
	job.finish()
	return job.get_instances()


## The work of scatter(), a small piece at a time.
func plan_scatter(coord: Vector2i, layer: StringName) -> ScatterJob:
	return ScatterJob.new(self, coord, layer)


## The nearest place to `near`, on the ground, with nothing solid within
## `radius` m of it. Knows nothing of what is part of a level.
func clear_spot(near: Vector3, radius: float) -> Vector3:
	return ScenerySpot.find(self, near, radius)


## Tells what is solid in `coords`, taken in that order, from any other scenery,
## to the millimetre. The same whatever was planned before.
func digest(coords: Array[Vector2i]) -> int:
	var told: PackedInt64Array = PackedInt64Array()
	for coord: Vector2i in coords:
		told.append_array(cell(coord).tell())
	return hash(told)


## The square of the land chunk `coord` is in.
func square_at(coord: Vector2i) -> Vector2i:
	return Vector2i((Vector2(coord) / rules.square_chunks).floor())


## Where `square` lies, x and z.
func square_area(square: Vector2i) -> Rect2:
	var side: float = rules.square_chunks * TerrainSettings.CHUNK_SIZE
	return Rect2(Vector2(square) * side, Vector2.ONE * side)


static func chunk_area(coord: Vector2i) -> Rect2:
	return Rect2(
		Vector2(coord * TerrainSettings.CHUNK_SIZE), Vector2.ONE * TerrainSettings.CHUNK_SIZE
	)


## The square of that number, as far as anybody has worked at it: whoever has
## let go of it finds it again as it was, or begins it anew.
func tract_of(square: Vector2i) -> SceneryTract:
	if _tracts.has(square):
		return _tracts[square]
	var tract: SceneryTract = _older_tracts.get(square)
	if tract == null:
		var reach: float = rules.spot_reach
		var middle: Vector2 = square_area(square).get_center()
		tract = SceneryTract.new(
			self, square, _kind_of(square),
			Rect2(middle - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), reach, false
		)
	if _tracts.size() >= TRACTS_REMEMBERED:
		_older_tracts = _tracts
		_tracts = {}
	_tracts[square] = tract
	return tract


## How many squares of the land are remembered now, at most: one may be among
## the new and the old.
func tract_count() -> int:
	return _tracts.size() + _older_tracts.size()


## What kind of place `square` is to have, or none.
func _kind_of(square: Vector2i) -> StringName:
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = hash([ground.ground_seed, square, SALT])
	if _order.is_empty() or draw.randf() >= rules.filled:
		return &""
	var x: int = -square.x if _is_mirrored else square.x
	var row: int = x if _is_turned else square.y
	var column: int = square.y if _is_turned else x
	return _order[posmod(_first + column + rules.order_step * row, _order.size())]


func _squares_round(at: Vector2, reach: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var side: float = rules.square_chunks * TerrainSettings.CHUNK_SIZE
	var low: Vector2i = Vector2i(((at - Vector2.ONE * reach) / side).floor())
	var high: Vector2i = Vector2i(((at + Vector2.ONE * reach) / side).floor())
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var square: Vector2i = Vector2i(x, z)
			var spots: Rect2 = Rect2(
				square_area(square).get_center() - Vector2.ONE * rules.spot_reach,
				Vector2.ONE * rules.spot_reach * 2.0
			)
			if at.distance_to(at.clamp(spots.position, spots.end)) <= reach:
				found.append(square)
	return found
