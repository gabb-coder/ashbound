class_name SceneryTramway
extends SceneryLine
## A narrow tramway from point to point, its corners rounded: track that lies
## on the ground, is torn up in places or gone; a viaduct where it runs
## straight across a deep hollow, low bridges over dips; wagons that were left
## on it when the fire came, or have left it.

const TRACK: float = 4.0
const TRACK_REACH: float = 1.5
## A corner is rounded over this much of the shorter way next to it, and at
## most so far, m.
const ROUNDED: float = 0.48
const ROUNDED_MOST: float = 90.0
const CURVE_PARTS: int = 24
## Track lies this much deeper than the ground in its middle, m: its bank goes
## down to either side.
const SUNK: float = 0.03
const TORN: StringName = &"tram_track_torn"
const TILT_MOST: float = 0.16
const PIECES_PER_STEP: int = 4

## The way it takes, in lengths of TRACK.
var path: PackedVector2Array = PackedVector2Array()
var bridges: TramBridges

## What each length of track is: a module, or empty for none that can be seen.
var track: Array[StringName] = []
## Which of them could be laid.
var laid: PackedByteArray = PackedByteArray()
var _work: Array[Callable] = []
var _next: int = 0
var _burn: float
var _trains: TramTrains
var _has_buffers: Vector2i


## `buffers`: whether it ends for good at its first (x) and last (y) point.
func _init(
	on: LineLand, by: SceneryLineRules, points: PackedVector2Array, from_seed: int,
	buffers: Vector2i = Vector2i.ZERO
) -> void:
	super(on, by, from_seed)
	_has_buffers = buffers
	path = _rounded(points)
	area = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		area = area.expand(point)
	area = area.grow(10.0)
	_burn = draw.randf_range(rules.burn_least, rules.burn_most)
	for index: int in points.size() - 1:
		_work.append(_find_bridges.bind(points[index], points[index + 1]))
	_work.append_array([_choose_track, _lay_track, _build_bridges, _put_ends, _put_trains])
	bridges = TramBridges.new(_burn)
	_trains = TramTrains.new(_burn)


func step() -> bool:
	if not _work.is_empty() and _work[0].call():
		_work.pop_front()
		_next = 0
	return _work.is_empty()


## The way through `points` in lengths of TRACK, or a little less.
static func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 1.0
	curve.add_point(points[0])
	for index: int in range(1, points.size() - 1):
		var back: Vector2 = points[index - 1] - points[index]
		var on: Vector2 = points[index + 1] - points[index]
		var out: float = minf(minf(back.length(), on.length()) * ROUNDED, ROUNDED_MOST)
		var from: Vector2 = points[index] + back.normalized() * out
		var to: Vector2 = points[index] + on.normalized() * out
		for part: int in CURVE_PARTS + 1:
			var share: float = float(part) / CURVE_PARTS
			curve.add_point(from.lerp(points[index], share).lerp(points[index].lerp(to, share), share))
	curve.add_point(points[-1])
	var long: float = curve.get_baked_length()
	var count: int = ceili(long / TRACK)
	var found: PackedVector2Array = PackedVector2Array()
	for index: int in count + 1:
		found.append(curve.sample_baked(long * index / count))
	return found


## Which lengths are whole, torn, bare or buried: in runs, as a track goes.
func _choose_track() -> bool:
	while track.size() < path.size() - 1:
		var luck: float = draw.randf()
		var run: int = draw.randi_range(rules.run_least, rules.run_most)
		var module: StringName = &"tram_track"
		if luck < rules.torn_share:
			module = TORN
		elif luck < rules.torn_share + rules.bare_share:
			module = &"tram_sleepers"
		elif luck < rules.torn_share + rules.bare_share + rules.buried_share:
			module = &""
			run = ceili(run * 0.4)
		else:
			run *= 2
		for index: int in run:
			track.append(module)
	track.resize(path.size() - 1)
	laid.resize(track.size())
	return true


func _lay_track() -> bool:
	for index: int in range(_next, mini(_next + PIECES_PER_STEP, track.size())):
		_lay(index)
	_next += PIECES_PER_STEP
	return _next >= track.size()


func _lay(index: int) -> void:
	var from: Vector2 = path[index]
	var to: Vector2 = path[index + 1]
	var middle: Vector2 = (from + to) * 0.5
	var variety: int = draw.randi() % 3
	var module: StringName = track[index]
	if bridges.carry(middle):
		return
	var a: Vector3 = land.foot(from)
	var b: Vector3 = land.foot(to)
	var slope: float = absf(b.y - a.y) / from.distance_to(to)
	if slope > rules.track_slope or not land.allows(middle, TRACK_REACH, 0.3, LineLand.SOLID):
		return
	take(middle, TRACK_REACH)
	laid[index] = 1
	if module.is_empty():
		return
	if slope > rules.track_slope_whole and module == &"tram_track":
		module = TORN
	put(module, frame_on(a, b, middle), Vector3.ONE, variety, _burn)


## A frame that goes from `a` to `b` and leans as the ground does across them,
## or nearly.
func frame_on(a: Vector3, b: Vector3, middle: Vector2) -> Transform3D:
	var way: Vector3 = (b - a).normalized()
	var side: Vector2 = Vector2(-way.z, way.x).normalized()
	var tilt: float = clampf(
		(land.height(middle + side) - land.height(middle - side)) * 0.5, -TILT_MOST, TILT_MOST
	)
	var across: Vector3 = Vector3(side.x, tilt, side.y).normalized()
	var up: Vector3 = across.cross(way).normalized()
	var ground: float = maxf(land.height(middle), (a.y + b.y) * 0.5)
	return Transform3D(
		Basis(way, up, way.cross(up)), Vector3(middle.x, ground - SUNK, middle.y)
	)


func _put_ends() -> bool:
	for end: int in 2:
		if _has_buffers[end] == 0:
			continue
		var from: Vector2 = path[1] if end == 0 else path[-2]
		var to: Vector2 = path[0] if end == 0 else path[-1]
		var place: Vector2 = land.nearest(to, 1.4)
		if land.allows(place, 1.4, 1.0, LineLand.SOLID):
			put(
				&"line_buffers", Transform3D(facing(to - from), land.foot(place)), Vector3.ONE, 0,
				_burn, 1.4
			)
	if draw.randf() < rules.water_share:
		_put_water()
	else:
		draw.randf()
	return true


func _put_water() -> void:
	var first: int = floori(draw.randf() * track.size())
	for turn: int in 24:
		var index: int = (first + turn * 5) % track.size()
		var way: Vector2 = (path[index + 1] - path[index]).normalized()
		var at: Vector2 = path[index] + way.orthogonal() * -2.9
		if (
			laid[index] == 1 and land.holds(at, 2.7) and land.rise(at).length() < 0.2
			and bridges.are_off(at)
			and land.allows(at, 2.0, 5.4, LineLand.SOLID | LineLand.UPRIGHT)
		):
			# Its spout reaches out over the line, to its own -z.
			put(&"water_stand", Transform3D(facing(-way), land.foot(at)), Vector3.ONE, 0, _burn, 2.0)
			return


func _find_bridges(a: Vector2, b: Vector2) -> bool:
	bridges.find_on(self, a, b)
	return true


func _build_bridges() -> bool:
	return bridges.build(self)


func _put_trains() -> bool:
	return _trains.put(self)
