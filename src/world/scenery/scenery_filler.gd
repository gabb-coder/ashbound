class_name SceneryFiller
extends RefCounted
## Sees to it that no piece of one chunk is bare: wherever nothing of any
## height is near enough, it puts a group of things down (SceneryGroup), or
## one of the smallest places. Another one does the same for what stands out
## against the sky. Knows only its own chunk, so that the next one need not be
## planned first.

## The chunk is looked at in squares of this side, m, and one counts as served
## only if all of it is: to its corners from its middle, m.
const SQUARE: float = 8.0
const TO_CORNER: float = 5.6568543
const SQUARES: int = 8
## So many spots are compared for each group, in steps of so many, and there
## are no more groups than this in a chunk.
const TRIES: int = 24
const TRIES_PER_STEP: int = 8
const MOST: int = 7
const SALT: int = 3571
## A spot counts for as little as this share of what it serves, by chance:
## always the best one would put all of them in the middles of the chunks.
const LEAST_WORTH: float = 0.45
## The smallest group reaches about so far, m: where not even that may stand,
## nothing is missing.
const LEAST_ROOM: float = 3.0

var _placing: SceneryPlacing
var _relief: SceneryRelief
## Whether it asks for something upright, of which groups it chooses, and the
## share of small places among them.
var _is_upright: bool
var _groups: Array[SceneryGroup]
var _small_share: float = 0.0
var _draw: RandomNumberGenerator = RandomNumberGenerator.new()
var _bare: PackedVector2Array = PackedVector2Array()
var _within: float
var _weights: float = 0.0
var _tried: int = 0
var _put: int = 0
var _has_looked: bool = false
var _best_worth: float = 0.0
var _best_at: Vector2
var _best: SceneryGroup
var _best_kind: StringName
var _best_turned: Vector2


func _init(placing: SceneryPlacing, relief: SceneryRelief, is_upright: bool) -> void:
	_placing = placing
	_relief = relief
	_is_upright = is_upright
	var rules: SceneryRules = placing.plan.rules
	if is_upright:
		_groups = rules.upright_groups
		_within = rules.nothing_upright_within - TO_CORNER
	else:
		_groups = rules.groups
		_within = rules.nothing_bare_within - TO_CORNER
		_small_share = 0.0 if rules.small_kinds.is_empty() else rules.small_share
	for group: SceneryGroup in _groups:
		_weights += group.weight


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if not _has_looked:
		_has_looked = true
		_look_for_bare()
		return _bare.is_empty() or _weights == 0.0
	for attempt: int in TRIES_PER_STEP:
		_try()
	if _tried % TRIES != 0:
		return false
	if _best_worth == 0.0:
		return true
	_put_best()
	_put += 1
	return _bare.is_empty() or _put >= MOST


func _look_for_bare() -> void:
	for row: int in SQUARES:
		for column: int in SQUARES:
			var middle: Vector2 = _placing.corner + (Vector2(column, row) + Vector2.ONE * 0.5) * SQUARE
			if not _is_served(middle) and _may_be_filled(middle):
				_bare.append(middle)


## What has to stay clear is not bare. Served from outside, it would have a row
## of things along its edge.
func _may_be_filled(middle: Vector2) -> bool:
	return _placing.plan.clearing.allows(
		middle, LEAST_ROOM, _placing.plan.ground.height_at(middle.x, middle.y),
		_placing.plan.rules.least_height, _what(_is_upright)
	)


static func _what(is_upright: bool) -> int:
	var what: int = SceneryClearing.SOLID | SceneryClearing.SEEDED
	return what | SceneryClearing.UPRIGHT if is_upright else what


func _is_served(middle: Vector2) -> bool:
	for at: Vector2 in _placing.upright if _is_upright else _placing.tall:
		if middle.distance_squared_to(at) <= _within * _within:
			return true
	return false


func _try() -> void:
	var plan: SceneryPlan = _placing.plan
	_draw.seed = hash([plan.ground.ground_seed, _placing.cell.coord, SALT, _is_upright, _tried])
	_tried += 1
	var near: Vector2 = _bare[_draw.randi() % _bare.size()]
	var off: Vector2 = Vector2(_draw.randf_range(-1.0, 1.0), _draw.randf_range(-1.0, 1.0))
	var kind: StringName = &""
	if _draw.randf() < _small_share:
		kind = plan.rules.small_kinds[_draw.randi() % plan.rules.small_kinds.size()]
	var group: SceneryGroup = _pick(_draw.randf() * _weights)
	var turn: float = _draw.randf() * TAU
	var reach: float = SceneryRecipes.radius(kind) if kind != &"" else group.radius()
	var rim: Vector2 = Vector2.ONE * reach
	var far: Vector2 = Vector2.ONE * TerrainSettings.CHUNK_SIZE
	var worth: float = _draw.randf_range(LEAST_WORTH, 1.0)
	var at: Vector2 = _turned_back(
		near + off * _within, _placing.corner + rim, _placing.corner + far - rim
	)
	var served: int = 0
	for middle: Vector2 in _bare:
		served += 1 if middle.distance_squared_to(at) <= _within * _within else 0
	worth *= served
	if worth <= _best_worth or not _may_stand(group, kind, at, reach):
		return
	_best_worth = worth
	_best_at = at
	_best = group
	_best_kind = kind
	_best_turned = Vector2(cos(turn), sin(turn))
	if kind == &"" and group.is_blown_over:
		_best_turned = plan.wind.rotated((turn / TAU - 0.5) * ScatterStand.LEAN_SWING)


## `at` thrown back from the rims it is over, for a clamp would set one thing
## beside the next along them.
static func _turned_back(at: Vector2, low: Vector2, high: Vector2) -> Vector2:
	return (low + (at - low).abs()).min(high - (high - at).abs()).clamp(low, high)


func _pick(chance: float) -> SceneryGroup:
	for group: SceneryGroup in _groups:
		chance -= group.weight
		if chance < 0.0:
			return group
	return _groups[0]


func _may_stand(group: SceneryGroup, kind: StringName, at: Vector2, reach: float) -> bool:
	var steepest: float = SceneryRules.rise_at(group.steepest)
	if _relief.rise(at.x, at.y).length_squared() > steepest * steepest:
		return false
	var what: int = _what(group.is_upright or kind != &"")
	var ground: float = _placing.plan.ground.height_at(at.x, at.y)
	return (
		_placing.is_free(at, reach, 0.0)
		and _placing.plan.clearing.allows(at, reach, ground, group.height(), what)
	)


func _put_best() -> void:
	_draw.seed = hash([
		_placing.plan.ground.ground_seed, _placing.cell.coord, SALT, _is_upright, -1 - _put
	])
	var ground: TerrainGenerator = _placing.plan.ground
	if _best_kind != &"":
		var site: ScenerySite = ScenerySite.new()
		site.kind = _best_kind
		site.from_seed = _draw.randi()
		site.radius = SceneryRecipes.radius(_best_kind)
		site.coord = _placing.cell.coord
		site.ground = ground
		var foot: Vector3 = Vector3(_best_at.x, ground.ground_height(_best_at.x, _best_at.y), _best_at.y)
		site.at = Transform3D(ScatterStand.upright(Vector3.UP, _best_turned), foot)
		_placing.add_site(site, site.pieces())
	else:
		for index: int in _best.figures.size():
			var place: Vector3 = _best.places[index]
			var side: Vector2 = Vector2(-_best_turned.y, _best_turned.x)
			var at: Vector2 = _best_at + _best_turned * place.x + side * place.z
			var turned: Vector2 = _best_turned.rotated(-deg_to_rad(place.y))
			_placing.put(
				_best.figures[index], _best.sizes[index],
				Vector3(at.x, ground.ground_height(at.x, at.y), at.y), turned, _draw
			)
		_placing.take(_best_at, _best.radius())
		# A place says so itself, where it is high enough.
		_placing.tall.append(_best_at)
	if _is_upright:
		_placing.upright.append(_best_at)
	_best_worth = 0.0
	_look_again()


func _look_again() -> void:
	var left: PackedVector2Array = PackedVector2Array()
	for middle: Vector2 in _bare:
		if not _is_served(middle):
			left.append(middle)
	_bare = left
