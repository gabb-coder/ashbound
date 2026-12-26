class_name SceneryTract
extends RefCounted
## One stretch of the land that has at most one place: a square of it, or a
## box of the ring round the yard. Finds the spot for the place and lays out
## the field walls that lead off from it, or one that has lost its place, a
## little at a time. They run on into the squares next to it, no further.
##
## Depends on nothing but the seed, the layout and its own number, never on
## what became of its neighbours.
##
## The plan keeps these, so none of them keeps the plan: it is handed in.

## Spots drawn in one step, spots looked at closely, and segments of wall laid.
const DRAWN_PER_STEP: int = 8
const SPOTS_PER_STEP: int = 3
const SEGMENTS_PER_STEP: int = 6
## Where the ground round a spot is looked at: as shares of the radius, so that
## no sine comes into it.
const ROUND: PackedVector2Array = [
	Vector2(1.0, 0.0), Vector2(0.7, 0.7), Vector2(0.0, 1.0), Vector2(-0.7, 0.7),
	Vector2(-1.0, 0.0), Vector2(-0.7, -0.7), Vector2(0.0, -1.0), Vector2(0.7, -0.7),
]
## A place is taken to be this high where something has to be seen over it, m.
const PLACE_HEIGHT: float = 12.0
## Of a way further off than this nobody would build a hamlet for it, m.
const WAY_IN_SIGHT: float = 200.0
## A spot with this share of the relief its kind can bear is good enough to
## look no further.
const LEVEL_SHARE: float = 0.6
const SALT: int = 7001
const WALLS: int = 2

var kind: StringName
## What stands in it, or null: only known once has_spot().
var site: ScenerySite
var walls: Array[SceneryFieldWall] = []

var _rule: SceneryKindRule
var _radius: float
## Where the middle of the place may be, and the furthest from the middle of
## that.
var _area: Rect2
var _reach: float
## Whether the most level spot is the best, whatever the kind wishes for.
var _is_ring: bool
var _draw: RandomNumberGenerator = RandomNumberGenerator.new()
## x and z of the spots still to be looked at, the best first, y their height.
var _spots: PackedVector3Array = PackedVector3Array()
var _next: int = 0
var _best: Vector3 = Vector3.INF
var _best_relief: float = INF
var _drawn: int = 0
var _has_spot: bool = false
## Whether the ropeways and tramways round here are laid: places keep off them.
var _knows_lines: bool = false
var _step_of_walls: int = 0


## `area` (x and z): the middle lies in it and within `reach` m of its own
## middle. An empty `of_kind`: it has no place.
func _init(
	plan: SceneryPlan, number: Vector2i, of_kind: StringName, area: Rect2, reach: float,
	is_ring: bool
) -> void:
	kind = of_kind
	_area = area
	_reach = reach
	_is_ring = is_ring
	_draw.seed = hash([plan.ground.ground_seed, number, SALT, is_ring])
	if kind.is_empty():
		_has_spot = true
		_add_line(plan)
		return
	_rule = plan.rules.rule_of(kind)
	_radius = SceneryRecipes.radius(kind)


## Does one small piece of the work. Returns whether that was the last.
func step(plan: SceneryPlan) -> bool:
	if not _has_spot and not _knows_lines:
		_knows_lines = plan.lines.step(_area.grow(_radius))
		if not _knows_lines:
			return false
	if not _has_spot and _drawn < plan.rules.tries:
		_draw_spots(plan)
	elif not _has_spot:
		_look_at_spots(plan)
	elif _step_of_walls < walls.size():
		if walls[_step_of_walls].step(plan, SEGMENTS_PER_STEP):
			_step_of_walls += 1
	return is_done()


func is_done() -> bool:
	return _has_spot and _step_of_walls >= walls.size()


func has_spot() -> bool:
	return _has_spot


## Finds its place at once, if it has one; the walls may wait.
func find_spot(plan: SceneryPlan) -> void:
	while not _has_spot:
		step(plan)


## Draws a few more spots and keeps those where the place would be allowed: all
## of them are drawn before the first is chosen, in the order its kind wishes
## for.
func _draw_spots(plan: SceneryPlan) -> void:
	var middle: Vector2 = _area.get_center()
	var what: int = (
		SceneryClearing.SOLID | SceneryClearing.UPRIGHT | SceneryClearing.PLACE
		| SceneryClearing.SEEDED
	)
	var until: int = mini(_drawn + DRAWN_PER_STEP, plan.rules.tries)
	while _drawn < until:
		_drawn += 1
		var at: Vector2 = _area.position + _area.size * Vector2(_draw.randf(), _draw.randf())
		at = _into_chunk(at)
		if at.distance_squared_to(middle) > _reach * _reach or not _area.has_point(at):
			continue
		if plan.ground.settings.is_pad(TerrainSettings.chunk_at(at.x, at.y)):
			continue
		if not _is_ring and plan.laid_out.is_near_place(at, kind, _rule.apart):
			continue
		var height: float = plan.ground.height_at(at.x, at.y)
		if (
			plan.clearing.allows(at, _radius, height, PLACE_HEIGHT, what)
			and not plan.lines.touches(at, _radius)
		):
			_spots.append(Vector3(at.x, height, at.y))
	if _drawn == plan.rules.tries:
		_put_in_order(plan.worn)


func _put_in_order(worn: WornGround) -> void:
	if _rule.wish == SceneryKindRule.Wish.BY_A_WAY:
		_put_by_ways(worn)
		return
	var wishes_low: bool = _rule.wish == SceneryKindRule.Wish.HOLLOW
	var spots: Array[Vector3] = []
	spots.assign(_spots)
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.y < b.y if wishes_low else a.y > b.y)
	_spots = PackedVector3Array(spots)


## The nearest to a worn way first, and as they were drawn where there is none
## in sight.
func _put_by_ways(worn: WornGround) -> void:
	var far: Dictionary[Vector3, float] = {}
	for spot: Vector3 in _spots:
		far[spot] = minf(worn.distance_to(spot.x, spot.z), WAY_IN_SIGHT)
	var spots: Array[Vector3] = []
	spots.assign(_spots)
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return far[a] < far[b] if far[a] != far[b] else a.y > b.y)
	_spots = PackedVector3Array(spots)


## The nearest point to `at` from which the place does not reach out of its
## chunk.
func _into_chunk(at: Vector2) -> Vector2:
	var low: Vector2 = Vector2(TerrainSettings.chunk_at(at.x, at.y) * TerrainSettings.CHUNK_SIZE)
	var rim: Vector2 = Vector2.ONE * _radius
	return at.clamp(low + rim, low + Vector2.ONE * TerrainSettings.CHUNK_SIZE - rim)


func _look_at_spots(plan: SceneryPlan) -> void:
	var wishes_level: bool = _rule.wish == SceneryKindRule.Wish.FLAT
	var wished: float = plan.rules.level_relief if wishes_level else plan.rules.any_relief
	if _rule.most_relief > 0.0:
		wished = _rule.most_relief * LEVEL_SHARE
	for spot: Vector3 in _spots.slice(_next, _next + SPOTS_PER_STEP):
		_next += 1
		var relief: float = relief_round(plan.ground, spot, _radius)
		if relief < _best_relief:
			_best = spot
			_best_relief = relief
		if relief <= wished and not _is_ring:
			_settle_on(plan, spot)
			return
	if _next < _spots.size():
		return
	var poorest: float = plan.rules.poor_relief if wishes_level else plan.rules.any_relief
	if _rule.most_relief > 0.0:
		poorest = _rule.most_relief
	_settle_on(plan, _best if _best_relief <= poorest else Vector3.INF)


## How far the ground rises and falls within `radius` m of `spot`, m.
static func relief_round(ground: TerrainGenerator, spot: Vector3, radius: float) -> float:
	var low: float = spot.y
	var high: float = spot.y
	for off: Vector2 in ROUND:
		var height: float = ground.height_at(spot.x + off.x * radius, spot.z + off.y * radius)
		low = minf(low, height)
		high = maxf(high, height)
	return high - low


## The way along the contour at `spot`, its left side downhill; where it is
## level the way `chance` (0 to 1) of a turn points.
static func along_slope(ground: TerrainGenerator, spot: Vector3, chance: float) -> Vector2:
	var normal: Vector3 = ground.ground_normal(spot.x, spot.z)
	var down: Vector2 = Vector2(normal.x, normal.z)
	if down.length_squared() > 0.0:
		return Vector2(down.y, -down.x).normalized()
	return Vector2(cos(chance * TAU), sin(chance * TAU))


func _settle_on(plan: SceneryPlan, spot: Vector3) -> void:
	_has_spot = true
	_spots.clear()
	if not spot.is_finite():
		_add_line(plan)
		return
	site = ScenerySite.new()
	site.kind = kind
	site.from_seed = _draw.randi()
	site.radius = _radius
	site.coord = TerrainSettings.chunk_at(spot.x, spot.z)
	site.ground = plan.ground
	var chance: float = _draw.randf()
	var along: Vector2 = Vector2(cos(chance * TAU), sin(chance * TAU))
	if _rule.looks_downhill:
		along = along_slope(plan.ground, spot, chance)
	var foot: Vector3 = Vector3(spot.x, plan.ground.ground_height(spot.x, spot.z), spot.z)
	site.at = Transform3D(ScatterStand.upright(Vector3.UP, along), foot)
	if not _rule.has_field_walls:
		_add_line(plan)
		return
	for side: int in WALLS:
		var way: Vector2 = along if side == 0 else -along
		var start: Vector2 = Vector2(spot.x, spot.z) + way * maxf(
			plan.rules.wall_start, _radius + 2.0
		)
		walls.append(SceneryFieldWall.new(plan, start, way, _draw.randi()))


## A boundary that begins anywhere in the square. All its numbers are drawn
## whether it is there or not.
func _add_line(plan: SceneryPlan) -> void:
	if _is_ring:
		return
	var chance: float = _draw.randf()
	var start: Vector2 = _area.position + _area.size * Vector2(_draw.randf(), _draw.randf())
	var turn: float = _draw.randf() * TAU
	var from_seed: int = _draw.randi()
	if chance < plan.rules.line_share:
		walls.append(SceneryFieldWall.new(plan, start, Vector2(cos(turn), sin(turn)), from_seed))
