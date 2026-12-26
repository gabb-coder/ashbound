class_name ScatterJob
extends RefCounted
## Works out what stands or lies about in one chunk of one of
## ScatterKit.layers(), a small piece at a time, as SceneryPlan.scatter() hands
## it out. The solid layers come from the chunk's cell; the others are strewn
## here, by chances of their own that change nothing solid.

## The chunk is looked at in squares of this side, m, a row at a time: how
## many of a thing lie in one goes by how much of a patch its middle is in. A
## patch ends over more than one of them.
const SQUARE: float = 8.0
const SQUARES: int = 8
const SQUARE_METRES_PER_HECTARE: float = 10000.0
## In one step so many squares are looked at, or fewer once so many things have
## been laid; and so many things have others strewn round them.
const SQUARES_PER_STEP: int = 16
const LAID_PER_STEP: int = 32
const THINGS_PER_STEP: int = 6
const SALT: int = 2741
## What is wide lies flat on the ground at its middle. If on one of these sides,
## this far out, the ground falls away under it by more than so much, m, as over
## a crest or at the edge of a top, there is none. What reaches less far from
## its middle than NARROW, m, need not be looked at; nor does a plant where the
## upward part of the ground's normal is over LEVEL: there are too many.
const SIDES: PackedVector2Array = [
	Vector2(0.8, 0.0), Vector2(-0.8, 0.0), Vector2(0.0, 0.8), Vector2(0.0, -0.8),
]
const HANGS: float = 0.15
const NARROW: float = 0.5
const LEVEL: float = 0.94
## Share of what lies at the foot of something that is on its lee side.
const IN_LEE: float = 0.7
## Among SceneryScatterRule.beside: the sides of a worn way.
const WAYS: StringName = &"ways"

var _plan: SceneryPlan
var _coord: Vector2i
var _corner: Vector2
var _is_pad: bool
var _instances: Dictionary[StringName, PackedFloat32Array] = {}
var _cell_job: SceneryJob
var _floor: ScatterFloor
var _relief: SceneryRelief
## Which of the plan's fields are still to be strewn.
var _fields: Array[int] = []
var _row: int = 0
var _column: int = 0
## How many are still to be laid in the square it is at.
var _left: int = 0
var _things: PackedVector2Array = PackedVector2Array()
var _thing: int = 0
var _draw: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(plan: SceneryPlan, coord: Vector2i, layer: StringName) -> void:
	_plan = plan
	_coord = coord
	_corner = Vector2(coord * TerrainSettings.CHUNK_SIZE)
	_is_pad = plan.ground.settings.is_pad(coord)
	if plan.rules == null:
		return
	_cell_job = plan.plan_cell(coord)
	if not ScatterKit.DRAWN_ONLY.has(layer):
		_fields = []
		_take_solid(layer)
		return
	if plan.is_bare(coord) and not _is_pad:
		return
	for index: int in plan.fields.size():
		if plan.fields[index].layer == layer:
			_fields.append(index)
	_floor = ScatterFloor.of(plan, coord)
	_relief = _floor.relief


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if _fields.is_empty():
		return true
	if not _cell_job.is_done():
		_cell_job.step()
	elif not _floor.is_done():
		_floor.step()
	elif _row < SQUARES:
		_strew_squares(_fields[0])
		if _row == SQUARES:
			_find_things()
	else:
		_strew_beside(_fields[0])
		if _thing >= _things.size():
			_fields.pop_front()
			_row = 0
	return _fields.is_empty()


func finish() -> void:
	while not step():
		pass


func is_done() -> bool:
	return _fields.is_empty()


## For each figure its instances. Whole once is_done().
func get_instances() -> Dictionary[StringName, PackedFloat32Array]:
	return _instances


func _take_solid(layer: StringName) -> void:
	_cell_job.finish()
	var here: SceneryCell = _cell_job.get_cell()
	for figure: StringName in here.scatter:
		if ScatterKit.layer_of(figure) == layer:
			_instances[figure] = here.scatter[figure]


func _strew_squares(index: int) -> void:
	var field: SceneryField = _plan.fields[index]
	var laid: int = 0
	for look: int in SQUARES_PER_STEP:
		if _left == 0:
			if _column == 0:
				_draw.seed = hash([_plan.ground.ground_seed, _coord, SALT, index, _row])
			var middle: Vector2 = _corner + (Vector2(_column, _row) + Vector2.ONE * 0.5) * SQUARE
			_left = floori(_how_many(field, middle) + _draw.randf())
		var low: Vector2 = _corner + Vector2(_column, _row) * SQUARE
		while _left > 0 and laid < LAID_PER_STEP:
			_lay(field.rule, low + Vector2(_draw.randf(), _draw.randf()) * SQUARE)
			_left -= 1
			laid += 1
		if _left > 0:
			return
		_column += 1
		if _column == SQUARES:
			_column = 0
			_row += 1
		if _row == SQUARES or laid == LAID_PER_STEP:
			return


## Of a thing in the square round `middle`, on the average.
func _how_many(field: SceneryField, middle: Vector2) -> float:
	var rule: SceneryScatterRule = field.rule
	var hectares: float = SQUARE * SQUARE / SQUARE_METRES_PER_HECTARE
	if _is_pad:
		var there: float = field.share_on_level(middle.x, middle.y)
		var stays: float = rule.on_pad * (rule.in_yard if _plan.rules.yard.has_point(middle) else 1.0)
		return lerpf(rule.outside_per_ha, rule.inside_per_ha, there) * hectares * stays
	var rise: Vector2 = _relief.rise(middle.x, middle.y)
	if rise.length_squared() > field.steepest * field.steepest:
		return 0.0
	var share: float = field.share_at(middle.x, middle.y, rise, _relief)
	return lerpf(rule.outside_per_ha, rule.inside_per_ha, share) * hectares


## Where the solid things stand that something lies at the feet of.
func _find_things() -> void:
	_things.clear()
	_thing = 0
	var rule: SceneryScatterRule = _plan.fields[_fields[0]].rule
	if rule.beside_each <= 0.0:
		return
	if rule.beside.has(WAYS) and not _is_pad:
		_things = SceneryVerges.in_area(_plan.worn, SceneryPlan.chunk_area(_coord))
	var here: SceneryCell = _cell_job.get_cell()
	for figure: StringName in here.scatter:
		if rule.beside.has(ScatterKit.layer_of(figure)):
			var floats: PackedFloat32Array = here.scatter[figure]
			for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
				_things.append(Vector2(floats[at + 3], floats[at + 11]))


func _strew_beside(index: int) -> void:
	var rule: SceneryScatterRule = _plan.fields[index].rule
	var chunk: Rect2 = SceneryPlan.chunk_area(_coord)
	for thing: Vector2 in _things.slice(_thing, _thing + THINGS_PER_STEP):
		_draw.seed = hash([_plan.ground.ground_seed, _coord, SALT, index, SQUARES + _thing])
		_thing += 1
		for each: int in floori(rule.beside_each + _draw.randf()):
			var off: Vector2 = Vector2(_draw.randf_range(-1.0, 1.0), _draw.randf_range(-1.0, 1.0))
			if _draw.randf() < IN_LEE and off.dot(_plan.wind) < 0.0:
				off = -off
			var at: Vector2 = thing + off * rule.beside_reach
			if chunk.has_point(at):
				_lay(rule, at)


func _lay(rule: SceneryScatterRule, at: Vector2) -> void:
	var figure: StringName = rule.figures[_draw.randi() % rule.figures.size()]
	var size: int = rule.largest
	for draw: int in rule.smallest_of:
		size = mini(size, _draw.randi_range(rule.smallest, rule.largest))
	var turn: float = _draw.randf_range(-PI, PI)
	var stays: float = _draw.randf()
	var tint: Vector3 = ScatterStand.look(_draw)
	var is_open: bool = _floor.is_open_at(at)
	if (
		not is_open and stays >= rule.on_way
		and _plan.clearing.is_on_way(at, _plan.rules.way_half + rule.off_way)
	):
		return
	var scale: float = ScatterKit.scale_of(figure, size)
	var under: Vector4 = _floor.under(at.x, at.y)
	if not is_open and not _plan.clearing.allows(
		at, ScatterKit.radius(figure, size), under.w, ScatterKit.BODY[figure].y * scale, 0
	):
		return
	var up: Vector3 = Vector3(under.x, under.y, under.z)
	var reach: float = ScatterKit.radius(figure, size)
	if (
		reach > NARROW and (up.y < LEVEL or not ScatterKit.PLANTS.has(figure))
		and _hangs_out(at, under.w, up, reach)
	):
		return
	if not _instances.has(figure):
		_instances[figure] = PackedFloat32Array()
	var basis: Basis = ScatterStand.upright(up, SceneryStands.turned_by(turn / PI, figure, _plan))
	ScatterStand.write(_instances[figure], basis * scale, Vector3(at.x, under.w, at.y), tint)


func _hangs_out(at: Vector2, height: float, up: Vector3, reach: float) -> bool:
	var falls: Vector2 = Vector2(up.x, up.z) / up.y
	for side: Vector2 in SIDES:
		var off: Vector2 = side * reach
		if height - falls.dot(off) - _floor.height_at(at + off) > HANGS:
			return true
	return false
