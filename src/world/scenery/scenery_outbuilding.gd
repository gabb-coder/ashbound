class_name SceneryOutbuilding
extends RefCounted
## Gives a chunk whose square of the land has its place elsewhere one of the
## small buildings that stood out in the fields: so that from anywhere one
## sees that people lived all over this land. A few spots are drawn and the one
## nearest under the shoulder of the hill is taken: people built out of the
## wind, and rock breaks out of a flank, not out of a crown. Only some hills
## have something on their very top; the shoulder of the others bears what is
## seen from afar. Where the chunk is all hillside, something with a small foot
## stands there: those slopes face whoever looks out from below. A chunk whose
## place lies in a dip gets one on the brow over it. Which one it is depends on
## the chunk's number, so that the next one along is another; but a hill has one
## crag at most, on a side of its own.

const SALT: int = 6007
const SPOTS_PER_STEP: int = 10
## So much of the work on its pieces is done at once: they are few.
const MAKING_PER_STEP: int = 2
## How the kinds are numbered from one row of chunks to the next.
const ROW_STEP: int = 3
const WITH_LINTEL: StringName = &"roofless_byre"
const CRAG: StringName = &"crag"
## A mill has to have ground under all of its round foot, whose stones go down
## KitWork.FOUNDATION: that far out from its middle, m.
const TOWER: StringName = &"tower_stump"
const TOWER_FOOT: float = 2.8
## What a top too pointed for a mill has instead.
const ON_A_POINT: StringName = &"stone_man"
## A crag breaks out this far from the top of its hill, m, on one of so many
## sides.
const CRAG_FROM_TOP: float = 46.0
## Nothing but what belongs on a top stands where the ground falls away to
## every side within this, m.
const POINT: float = 20.0

var _placing: SceneryPlacing
var _draw: RandomNumberGenerator = RandomNumberGenerator.new()
var _hill: SceneryHill
## The best spots are at this height and next under it, m.
var _shoulder: float = INF
var _is_top: bool = false
## Whether the top is in this chunk and nothing is to stand on it.
var _is_top_bare: bool = false
## What may stand here, what is wished for first, and for each the best spot
## that will do for it. As soon as there is one, those after it are done with.
var _kinds: Array[StringName] = []
var _bests: PackedVector3Array = PackedVector3Array()
var _radius: float = 0.0
## No spot lower than this will do, m.
var _least: float = -INF
var _tried: int = -1
var _making: SitePieces
var _site: ScenerySite


func _init(placing: SceneryPlacing) -> void:
	_placing = placing


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	var rules: SceneryRules = _placing.plan.rules
	if _tried < 0:
		_tried = 0
		if not _begin(rules):
			return true
	if _tried < rules.outbuilding_tries:
		_look(rules)
		return _tried >= rules.outbuilding_tries and not _settle()
	for turn: int in MAKING_PER_STEP:
		if not _making.is_done():
			_making.step()
	if not _making.is_done():
		return false
	_placing.add_site(_site, _making.pieces)
	return true


## Returns whether there is to be one here at all.
func _begin(rules: SceneryRules) -> bool:
	var plan: SceneryPlan = _placing.plan
	if plan.outbuildings.is_empty():
		return false
	_draw.seed = hash([plan.ground.ground_seed, _placing.cell.coord, SALT])
	if _draw.randf() >= rules.outbuilding_share:
		return false
	for site: ScenerySite in _placing.cell.sites:
		_least = maxf(_least, site.at.origin.y + rules.brow_over_place)
	_look_at_hill(rules)
	_kinds = _wished_for(rules)
	for kind: StringName in _kinds:
		_radius = maxf(_radius, SceneryRecipes.radius(kind))
		_bests.append(Vector3.INF)
	return true


## Finds the hill the chunk is on, how high on it things go here, and whether
## this is where something may stand on its top.
func _look_at_hill(rules: SceneryRules) -> void:
	var ground: TerrainGenerator = _placing.plan.ground
	var here: Rect2 = SceneryPlan.chunk_area(_placing.cell.coord)
	_hill = SceneryHill.new(ground, here.get_center())
	if _hill.height < rules.hill_least:
		return
	var luck: RandomNumberGenerator = _luck_of_hill()
	var has_top: bool = here.has_point(Vector2(_hill.top.x, _hill.top.z))
	_is_top = has_top and luck.randf() < rules.top_share
	_is_top_bare = has_top and not _is_top
	if not _is_top:
		_shoulder = _hill.up(_draw.randf_range(rules.shoulder.x, rules.shoulder.y))


## Chance that is the same for every chunk of one hill.
func _luck_of_hill() -> RandomNumberGenerator:
	var luck: RandomNumberGenerator = RandomNumberGenerator.new()
	luck.seed = hash([_placing.plan.ground.ground_seed, _hill.number, SALT])
	return luck


func _wished_for(rules: SceneryRules) -> Array[StringName]:
	var plan: SceneryPlan = _placing.plan
	var kinds: Array[StringName] = []
	var tops: Array[StringName] = []
	if _is_top:
		tops = rules.allowed_in(plan.layout, rules.hilltop_kinds)
	elif _is_top_bare:
		tops = rules.allowed_in(plan.layout, rules.brow_kinds)
	if not tops.is_empty():
		kinds.append(_one_of(tops))
		if kinds[0] == TOWER and tops.has(ON_A_POINT):
			kinds.append(ON_A_POINT)
	elif _has_crag(rules):
		kinds.append(CRAG)
	kinds.append(_one_of(plan.outbuildings))
	if not plan.hillside_kinds.is_empty():
		kinds.append(_one_of(plan.hillside_kinds))
		kinds.append(plan.hillside_kinds[0])
	return kinds


## Whether the one crag of this hill is to break out in this chunk.
func _has_crag(rules: SceneryRules) -> bool:
	var luck: RandomNumberGenerator = _luck_of_hill()
	luck.randf()
	if luck.randf() >= rules.crag_share:
		return false
	var way: Vector2 = SceneryTract.ROUND[luck.randi() % SceneryTract.ROUND.size()]
	var at: Vector2 = Vector2(_hill.top.x, _hill.top.z) + way * CRAG_FROM_TOP
	return TerrainSettings.chunk_at(at.x, at.y) == _placing.cell.coord


func _one_of(kinds: Array[StringName]) -> StringName:
	var coord: Vector2i = _placing.cell.coord
	var first: int = posmod(_placing.plan.ground.ground_seed, kinds.size())
	return kinds[posmod(first + coord.x + coord.y * ROW_STEP, kinds.size())]


## How far the ground under one of these may rise and fall, m.
static func relief_for(kind: StringName, rules: SceneryRules) -> float:
	if rules.hillside_steepest.has(kind):
		var wide: float = 2.0 * SceneryRecipes.radius(kind)
		return wide * SceneryRules.rise_at(rules.hillside_steepest[kind])
	return rules.lintel_relief if kind == WITH_LINTEL else rules.outbuilding_relief


func _look(rules: SceneryRules) -> void:
	var plan: SceneryPlan = _placing.plan
	var what: int = (
		SceneryClearing.SOLID | SceneryClearing.UPRIGHT | SceneryClearing.PLACE
		| SceneryClearing.SEEDED
	)
	for index: int in SPOTS_PER_STEP:
		_tried += 1
		var at: Vector2 = _placing.spot(Vector2(_draw.randf(), _draw.randf()), _radius)
		var spot: Vector3 = Vector3(at.x, plan.ground.height_at(at.x, at.y), at.y)
		if spot.y < _least or (_bests[0].is_finite() and not _is_better(spot, _bests[0])):
			continue
		if not _is_top and SceneryHill.is_point(plan.ground, spot, POINT):
			continue
		if not _placing.is_free(at, _radius, 0.0) or _is_by_a_place(at):
			continue
		if not plan.clearing.allows(at, _radius, spot.y, SceneryTract.PLACE_HEIGHT, what):
			continue
		_offer(spot, rules)


## The highest is the best as far as the shoulder; over that, the lowest.
func _is_better(spot: Vector3, than: Vector3) -> bool:
	return absf(spot.y - _shoulder) < absf(than.y - _shoulder) if (
		is_finite(_shoulder)
	) else spot.y > than.y


## Takes `spot` for the first kind it will do for, if none before that has one.
func _offer(spot: Vector3, rules: SceneryRules) -> void:
	for index: int in _kinds.size():
		var kind: StringName = _kinds[index]
		var has_one: bool = _bests[index].is_finite()
		if not has_one or _is_better(spot, _bests[index]):
			var relief: float = SceneryTract.relief_round(
				_placing.plan.ground, spot, SceneryRecipes.radius(kind)
			)
			if relief <= relief_for(kind, rules) and _bears(spot, kind, rules):
				_bests[index] = spot
				return
		if has_one:
			return


## Whether `spot` is one for this `kind` whatever the chunk is like: on a
## point only what belongs there, and a mill only where its foot is covered.
func _bears(spot: Vector3, kind: StringName, rules: SceneryRules) -> bool:
	var ground: TerrainGenerator = _placing.plan.ground
	if not rules.hilltop_kinds.has(kind) and SceneryHill.is_point(ground, spot, POINT):
		return false
	if kind != TOWER:
		return true
	for off: Vector2 in SceneryTract.ROUND:
		var at: Vector2 = Vector2(spot.x, spot.z) + off * TOWER_FOOT
		if spot.y - ground.height_at(at.x, at.y) > KitWork.FOUNDATION:
			return false
	return true


## Whether it would crowd one of those round the yard or put down by hand.
func _is_by_a_place(at: Vector2) -> bool:
	return _placing.plan.laid_out.is_near_place(at, _kinds[0], 0.0)


## Returns whether a spot was found.
func _settle() -> bool:
	var which: int = 0
	while which < _kinds.size() and not _bests[which].is_finite():
		which += 1
	if which == _kinds.size():
		return false
	var plan: SceneryPlan = _placing.plan
	var best: Vector3 = _bests[which]
	_site = ScenerySite.new()
	_site.kind = _kinds[which]
	_site.from_seed = _draw.randi()
	_site.radius = SceneryRecipes.radius(_site.kind)
	_site.coord = _placing.cell.coord
	_site.ground = plan.ground
	var foot: Vector3 = Vector3(best.x, plan.ground.ground_height(best.x, best.z), best.z)
	_site.at = Transform3D(
		ScatterStand.upright(Vector3.UP, SceneryTract.along_slope(plan.ground, best, _draw.randf())),
		foot
	)
	_making = SitePieces.new(_site)
	return true
