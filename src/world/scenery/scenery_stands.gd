class_name SceneryStands
extends RefCounted
## Fills one chunk with one sort of solid thing by chance: so many to look for,
## each with chances of its own, a few at a time.

## So many are looked for in one step, or fewer once so many of them have come
## as far as asking whether there is room.
const PER_STEP: int = 10
const PLACED_PER_STEP: int = 5
const SQUARE_METRES_PER_HECTARE: float = 10000.0

var _placing: SceneryPlacing
var _field: SceneryField
var _relief: SceneryRelief
var _number: int
var _draw: RandomNumberGenerator = RandomNumberGenerator.new()
## How many stand here whether or not there is a patch, how many there would be
## if all of it were the middle of one, how many of those there are to look
## for, and how many have been.
var _outside: int = 0
var _full: int = 0
var _count: int = 0
var _next: int = -1


## `number`: which of SceneryRules.scatter it is.
func _init(
	placing: SceneryPlacing, field: SceneryField, relief: SceneryRelief, number: int
) -> void:
	_placing = placing
	_field = field
	_relief = relief
	_number = number


## Looks for a few more. Returns whether those were the last.
func step() -> bool:
	if _next < 0:
		_count_them()
		_next = 0
		return _count == 0
	var until: int = mini(_next + PER_STEP, _count)
	var placed: int = 0
	while _next < until and placed < PLACED_PER_STEP:
		placed += 1 if _try(_next) else 0
		_next += 1
	return _next >= _count


func _count_them() -> void:
	var rule: SceneryScatterRule = _field.rule
	var hectares: float = TerrainSettings.CHUNK_SIZE ** 2 / SQUARE_METRES_PER_HECTARE
	_seed(-1)
	var part: float = _draw.randf()
	_outside = floori(rule.outside_per_ha * hectares + part)
	_full = maxi(floori(rule.inside_per_ha * hectares + part), _outside)
	# The last of them ask for more of a patch than there is anywhere here.
	var most: float = _field.most_in(_placing.cell.coord, _relief)
	_count = _outside + ceili((_full - _outside) * most)


## Every one has a generator of its own and draws all its numbers first, so
## that one that falls out otherwise on another machine changes only itself.
## Returns whether the ground was right for it.
func _try(index: int) -> bool:
	_seed(index)
	var rule: SceneryScatterRule = _field.rule
	var share: Vector2 = Vector2(_draw.randf(), _draw.randf())
	var figure: StringName = rule.figures[_draw.randi() % rule.figures.size()]
	var size: int = rule.largest
	for draw: int in rule.smallest_of:
		size = mini(size, _draw.randi_range(rule.smallest, rule.largest))
	var turn: float = _draw.randf_range(-1.0, 1.0)
	var at: Vector2 = _placing.spot(share, ScatterStand.reach_of(figure, size))
	var rise: Vector2 = _relief.rise(at.x, at.y)
	if rise.length_squared() > _field.steepest * _field.steepest:
		return false
	if index >= _outside:
		var needed: float = float(index - _outside) / (_full - _outside)
		if needed >= _field.share_at(at.x, at.y, rise, _relief):
			return false
	var what: int = SceneryClearing.SOLID | SceneryClearing.SEEDED
	if _field.layer == ScatterKit.TREES:
		what |= SceneryClearing.UPRIGHT
	var turned: Vector2 = turned_by(turn, figure, _placing.plan)
	_placing.stand(figure, size, at, turned, rule.apart, what, _draw)
	return true


## The way the x of `figure` points for a chance of -1 to 1.
static func turned_by(chance: float, figure: StringName, plan: SceneryPlan) -> Vector2:
	if ScatterStand.BLOWN.has(figure):
		return plan.wind.rotated(chance * ScatterStand.LEAN_SWING)
	if figure == ScatterStand.BEDDED:
		var swing: float = deg_to_rad(plan.rules.beds_swing)
		return -plan.rules.beds_toward.normalized().rotated(chance * swing)
	return Vector2(cos(chance * PI), sin(chance * PI))


func _seed(index: int) -> void:
	var coord: Vector2i = _placing.cell.coord
	_draw.seed = hash([_placing.plan.ground.ground_seed, coord, _number, index])
