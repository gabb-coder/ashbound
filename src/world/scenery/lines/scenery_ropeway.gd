class_name SceneryRopeway
extends SceneryLine
## An aerial ropeway along a few points: a support at each of them, towers in
## between, two ropes over all of them and what still hangs from those. Some
## towers have come down, and the ropes with them.

const STATION: StringName = &"line_station"
const STATION_HIGH: float = 7.0
const TOWER_REACH: float = 3.6
const DOWN_REACH: float = 5.6
## Heights come in steps of this, so that the kit builds few different ones.
const HEIGHT_STEP: float = 1.0
## How much higher a tower gets for each metre its foot lies under the line
## from one neighbour to the other.
const RAISE: float = 0.4
const SEEDS: int = 4001

var _points: PackedVector2Array
var _point_seeds: PackedInt32Array
## Whether the last support is this line's own or the first of the next.
var _owns_last: bool
var _last_along: Vector2
var _supports: Array[RopewaySupport] = []
## Where towers go: x and z, and which of `_points` it is, or -1.
var _spots: PackedVector3Array = PackedVector3Array()
var _next: int = 0
var _next_span: int = 0
var _spans: RopewaySpans
var _burn: float
var _build: int


## `points`: at each stands a support, whose looks come from the number for it
## in `point_seeds`, so that two lines that meet there agree on it. The last
## one is another line's, whose way is `last_along`, unless `owns_last`.
func _init(
	on: LineLand, by: SceneryLineRules, points: PackedVector2Array, from_seed: int,
	point_seeds: PackedInt32Array, owns_last: bool, last_along: Vector2 = Vector2.ZERO
) -> void:
	super(on, by, from_seed)
	_points = points
	_point_seeds = point_seeds
	_owns_last = owns_last
	_last_along = last_along
	area = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		area = area.expand(point)
	area = area.grow(TOWER_REACH + DOWN_REACH * 2.0)
	_burn = draw.randf_range(rules.burn_least, rules.burn_most)
	_build = draw.randi()
	_spans = RopewaySpans.new(_burn)
	_find_spots()


func step() -> bool:
	if _next < _spots.size():
		_stand(_next)
		_next += 1
	elif _next_span < _supports.size() - 1:
		_spans.hang(self, _supports[_next_span], _supports[_next_span + 1])
		_next_span += 1
	return _next >= _spots.size() and _next_span >= _supports.size() - 1


func supports() -> Array[RopewaySupport]:
	return _supports


func _find_spots() -> void:
	for index: int in _points.size():
		_spots.append(Vector3(_points[index].x, index, _points[index].y))
		if index + 1 == _points.size():
			return
		var way: Vector2 = _points[index + 1] - _points[index]
		var spans: int = maxi(roundi(way.length() / (
			(rules.span_least + rules.span_most) * 0.5
		)), 1)
		var slack: float = (rules.span_most - rules.span_least) / way.length()
		for tower: int in range(1, spans):
			var share: float = float(tower) / spans + draw.randf_range(-0.25, 0.25) * slack
			var at: Vector2 = _points[index] + way * share
			_spots.append(Vector3(at.x, -1.0, at.y))


func _along_at(index: int) -> Vector2:
	var before: Vector3 = _spots[maxi(index - 1, 0)]
	var after: Vector3 = _spots[mini(index + 1, _spots.size() - 1)]
	return Vector2(after.x - before.x, after.z - before.z).normalized()


func _stand(index: int) -> void:
	var spot: Vector3 = _spots[index]
	var at: Vector2 = Vector2(spot.x, spot.z)
	var along: Vector2 = _along_at(index)
	if spot.y >= 0.0:
		var is_last: bool = index == _spots.size() - 1
		var is_shared: bool = is_last and not _owns_last
		var end: RopewaySupport = _support_at(
			at, _last_along if is_shared else along, _point_seeds[int(spot.y)], not is_shared
		)
		if end != null:
			_supports.append(end)
		return
	# All numbers are drawn, whatever becomes of the tower.
	var luck: float = draw.randf()
	var lean: Vector2 = Vector2(draw.randf_range(-1.0, 1.0), draw.randf_range(-1.0, 1.0))
	var variety: int = draw.randi() % 2
	var is_other: bool = draw.randf() < 0.3
	var falls: float = draw.randf_range(-1.0, 1.0)
	var build: int = _build + (draw.randi() % 3 + 1 if is_other else 0)
	var place: Vector2 = _place_near(at, along, TOWER_REACH)
	if not place.is_finite():
		return
	var made: RopewaySupport = RopewaySupport.new()
	made.module = KitLinesTowers.TOWERS[posmod(build, KitLinesTowers.TOWERS.size())]
	made.variety = variety
	made.high = _height_at(index, place)
	made.frame = Transform3D(facing(along), land.foot(place))
	var up_to: float = rules.fallen_share
	if luck < up_to:
		_lay_down(place, along, falls, made.high)
		return
	up_to += rules.broken_share
	if luck < up_to:
		put(&"line_stump", made.frame, Vector3.ONE, variety, 0.7, 2.6)
		_spans.put_fallen_tray(self, place + along * 4.5)
		return
	up_to += rules.leaning_share
	if luck < up_to:
		var tilt: Vector2 = lean * deg_to_rad(rules.lean_most)
		made.frame.basis = made.frame.basis * Basis.from_euler(Vector3(tilt.x, 0.0, tilt.y))
	_supports.append(made)
	put(made.module, made.frame, _measure(made), variety, _burn, 2.6)


## The support at a point where lines meet: always upright. Null if none may
## stand there.
func _support_at(at: Vector2, along: Vector2, from_seed: int, is_own: bool) -> RopewaySupport:
	var luck: RandomNumberGenerator = RandomNumberGenerator.new()
	luck.seed = hash([from_seed, SEEDS])
	var made: RopewaySupport = RopewaySupport.new()
	var is_station: bool = luck.randf() < rules.station_share
	made.module = STATION if is_station else KitLinesTowers.TOWERS[luck.randi() % 4]
	made.high = STATION_HIGH if is_station else snappedf(
		(rules.tower_least + rules.tower_most) * 0.5, HEIGHT_STEP
	)
	made.variety = luck.randi() % 2
	var burn: float = luck.randf_range(rules.burn_least, rules.burn_most)
	var size: Vector3 = _measure(made)
	var reach: float = SceneryKit.radius(
		SceneryPiece.make(made.module, Transform3D.IDENTITY, size, made.variety)
	)
	var place: Vector2 = land.nearest(at, reach)
	made.frame = Transform3D(facing(along), land.foot(place))
	if not land.allows(place, reach, made.high, LineLand.SOLID | LineLand.UPRIGHT):
		return null
	if is_own:
		put(made.module, made.frame, size, made.variety, burn, reach)
	return made


static func _measure(of: RopewaySupport) -> Vector3:
	var size: Vector3 = SceneryKit.usual_size(of.module)
	return Vector3(size.x, of.high, size.z)


## The nearest place to `at` along the line where a tower may stand.
func _place_near(at: Vector2, along: Vector2, reach: float) -> Vector2:
	for turn: int in rules.shifts * 2 + 1:
		var off: float = rules.shift * ceilf(turn * 0.5) * (1.0 if turn % 2 == 1 else -1.0)
		var place: Vector2 = land.nearest(at + along * off, reach)
		if (
			land.rise(place).length() <= rules.tower_slope
			and land.allows(
				place, reach, rules.tower_most, LineLand.SOLID | LineLand.UPRIGHT
			)
		):
			return place
	return Vector2.INF


func _height_at(index: int, place: Vector2) -> float:
	var before: Vector3 = _spots[index - 1]
	var after: Vector3 = _spots[index + 1]
	var beside: float = (
		land.height(Vector2(before.x, before.z)) + land.height(Vector2(after.x, after.z))
	) * 0.5
	var middle: float = (rules.tower_least + rules.tower_most) * 0.5
	return snappedf(clampf(
		middle + (beside - land.height(place)) * RAISE, rules.tower_least, rules.tower_most
	), HEIGHT_STEP)


func _lay_down(place: Vector2, along: Vector2, falls: float, high: float) -> void:
	var way: Vector2 = (along * signf(falls) + along.orthogonal() * falls).normalized()
	var at: Vector2 = land.nearest(place + way * high * 0.42, DOWN_REACH)
	if not land.allows(at, DOWN_REACH, 1.0, LineLand.SOLID):
		return
	var rise: Vector2 = land.rise(at, 4.0)
	var up: Vector3 = Vector3(-rise.x, 1.0, -rise.y).normalized()
	put(
		&"line_down", Transform3D(ScatterStand.upright(up, way), land.foot(at)),
		Vector3.ONE, 0, _burn, DOWN_REACH * 0.8
	)
