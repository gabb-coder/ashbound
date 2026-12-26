extends RefCounted
## For world_smoke.gd: where its players stand, run and aim, so that nothing
## that fills the land is in the way of what the check is about. Worked out
## from the seed alone, by every peer for itself, before there is a session.
## Of the ways that are free for the run it takes the first from whose end
## there are both a hill and a building to shoot at, each found along the path
## a round really flies. All places are canonical x and z.

const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## Room round a player who is put down, and to either side of the run, m.
const ROOM: float = 3.0
const RUN_ROOM: float = 1.5
## The run is moved aside in steps of so much until its way is free, m.
const ASIDE: float = 2.0
const MOST_ASIDE: int = 30
const EYE: float = 1.62
## The hillside: turned away from the run by up to so many steps, which is all
## the way round, a round and those that stray from it by so much go further
## than this, m.
const TURN: float = 0.02
const MOST_TURNS: int = 157
const STRAY: float = 0.025
const HILL_FROM: float = 220.0
## The building: not loaded for whoever stands where the run ends, at least so
## large each way, m, and hit by those that stray too when it is aimed over
## the sights. Whoever aims at it stands within so much of the end of the run
## to any side, and hits it no further than that from where it was aimed at, m.
const FAR_CHUNKS: int = 3
const FURTHEST_CHUNKS: int = 5
const LEAST_HALF: float = 0.7
const SIGHTED_STRAY: float = 0.0025
const STANDS_OFF: float = 1.5
const HITS_OFF: float = 2.0
## Nothing solid stands nearer than this to the way there, as far as it is
## looked at every so many metres: a stake two centimetres thick is missed by
## all the rounds tried here and hit by the one that is fired, m.
const CLEAR_BY: float = 0.6
const LOOKS_EVERY: float = 0.5
## Times the sights are set higher or lower to bring a round onto a point.
const SIGHTINGS: int = 4

var host_at: Vector2
var late_at: Vector2
var run_from: Vector2
## Radians, as Player.get_yaw() and get_pitch() have them.
var hill_aim: Vector2
## Where the round aimed at the hill lands, and the point of the building to
## aim at (sights_on): INF if there is none.
var hill_at: Vector3 = Vector3.INF
var wall_at: Vector3 = Vector3.INF

var _plan: SceneryPlan
## Rays are answered as they are where nothing is loaded.
var _far: FarScenery
var _ground: FarGround
var _holder: Node3D = Node3D.new()


func _init(
	of_seed: int, host_near: Vector2, late_near: Vector2, run_near: Vector2, way: Vector2,
	length: float
) -> void:
	var rules: SceneryRules = load("res://src/world/scenery/default_scenery_rules.tres")
	var terrain: TerrainSettings = load("res://src/world/default_terrain.tres")
	var generator: TerrainGenerator = TerrainGenerator.new(terrain, of_seed)
	_plan = SceneryPlan.new(generator, rules, rules.layout_of(false, of_seed))
	var nothing_loaded: Callable = func(_coord: Vector2i) -> bool: return false
	_far = FarScenery.new(_plan, _holder, nothing_loaded)
	_ground = FarGround.new(generator, _holder, nothing_loaded)
	host_at = _clear_spot(host_near)
	late_at = _clear_spot(late_near)
	_find_run(run_near, way, length)
	_far = null
	_holder.free()


func _clear_spot(near: Vector2) -> Vector2:
	var spot: Vector3 = _plan.clear_spot(Vector3(near.x, 0.0, near.y), ROOM)
	return Vector2(spot.x, spot.z)


## The way the sights have to look from `eye` for a round to pass through
## `point`, near or beyond the range they are set for.
static func sights_on(point: Vector3, eye: Vector3) -> Vector2:
	var way: Vector3 = eye.direction_to(point)
	var aim: Vector2 = Vector2(atan2(-way.x, -way.z), asin(way.y))
	var across: float = Vector2(point.x - eye.x, point.z - eye.z).length()
	for _sighting: int in SIGHTINGS:
		var before: Vector3 = Vector3.ZERO
		for offset: Vector3 in _path(aim):
			var flown: float = Vector2(offset.x, offset.z).length()
			if flown >= across:
				var share: float = inverse_lerp(
					Vector2(before.x, before.z).length(), flown, across
				)
				aim.y += atan2(point.y - eye.y - lerpf(before.y, offset.y, share), across)
				break
			before = offset
	return aim


func _find_run(near: Vector2, way: Vector2, length: float) -> void:
	run_from = near
	for step: int in MOST_ASIDE * 2:
		var aside: float = ceilf(step / 2.0) * ASIDE * (1.0 if step % 2 == 0 else -1.0)
		run_from = near + way.orthogonal() * aside
		if not range(-int(ROOM), int(length + ROOM)).all(func(along: int) -> bool:
			return ScenerySpot.is_clear(_plan, run_from + way * along, RUN_ROOM)):
			continue
		var end: Vector2 = run_from + way * length
		var eye: Vector3 = Vector3(
			end.x, _ground.generator.ground_height(end.x, end.y) + EYE, end.y
		)
		if _find_hill(eye, atan2(-way.x, -way.y)) and _find_wall(eye):
			return
	push_error("There is no free way for the run near %v with something to shoot at" % near)


## The nearest way to `yaw` along which rounds meet a hill, and nothing else.
## Returns whether there is one.
func _find_hill(eye: Vector3, yaw: float) -> bool:
	for up: float in [0.025, 0.015, 0.035, 0.005]:
		for step: int in MOST_TURNS * 2:
			var turn: float = ceilf(step / 2.0) * TURN * (1.0 if step % 2 == 0 else -1.0)
			hill_aim = Vector2(yaw + turn, up)
			if _strays(hill_aim, STRAY).all(_meets_hill.bind(eye)):
				hill_at = _fly(eye, hill_aim)[0]
				return true
	return false


func _meets_hill(aim: Vector2, eye: Vector3) -> bool:
	var struck: Array = _fly(eye, aim)
	return not struck.is_empty() and not struck[1] and eye.distance_to(struck[0]) > HILL_FROM


## Something solid that is hit from wherever the runner may have stopped.
## Returns whether there is any.
func _find_wall(eye: Vector3) -> bool:
	var here: Vector2i = TerrainSettings.chunk_at(eye.x, eye.z)
	for x: int in range(-FURTHEST_CHUNKS, FURTHEST_CHUNKS + 1):
		for z: int in range(-FURTHEST_CHUNKS, FURTHEST_CHUNKS + 1):
			if not _is_far(Vector2i(x, z)):
				continue
			var cell: SceneryCell = _plan.cell(here + Vector2i(x, z))
			for index: int in cell.boxes.size():
				var half: Vector3 = cell.halves[index]
				if half.y < LEAST_HALF or maxf(half.x, half.z) < LEAST_HALF:
					continue
				var struck: Array = _fly(eye, sights_on(cell.boxes[index].origin, eye))
				if struck.is_empty() or not struck[1]:
					continue
				wall_at = struck[0]
				# Something else may stand in the way, and nearer.
				var there: Vector2i = TerrainSettings.chunk_at(wall_at.x, wall_at.z)
				if (
					_is_far(there - here) and _stands(eye).all(_meets_wall)
					and _stands(eye).all(_is_free_to_wall)
				):
					return true
	wall_at = Vector3.INF
	return false


static func _is_far(offset: Vector2i) -> bool:
	return maxi(absi(offset.x), absi(offset.y)) >= FAR_CHUNKS


func _meets_wall(eye: Vector3) -> bool:
	return _strays(sights_on(wall_at, eye), SIGHTED_STRAY).all(func(aim: Vector2) -> bool:
		var struck: Array = _fly(eye, aim)
		return (
			not struck.is_empty() and struck[1] and wall_at.distance_to(struck[0]) < HITS_OFF
		)
	)


## Whether nothing but what is aimed at stands within CLEAR_BY of the way of a
## round fired from `eye`.
func _is_free_to_wall(eye: Vector3) -> bool:
	var points: PackedVector3Array = []
	var chunks: Dictionary[Vector2i, bool] = {}
	var before: Vector3 = eye
	for offset: Vector3 in _path(sights_on(wall_at, eye)):
		var to: Vector3 = eye + offset
		var looks: int = maxi(ceili(before.distance_to(to) / LOOKS_EVERY), 1)
		for look: int in looks:
			var point: Vector3 = before.lerp(to, float(look) / looks)
			if point.distance_to(wall_at) < HITS_OFF:
				return chunks.keys().all(_is_free_of.bind(points))
			points.append(point)
			for x: float in [-CLEAR_BY, CLEAR_BY]:
				for z: float in [-CLEAR_BY, CLEAR_BY]:
					chunks[TerrainSettings.chunk_at(point.x + x, point.z + z)] = true
		before = to
	return false


func _is_free_of(chunk: Vector2i, points: PackedVector3Array) -> bool:
	var cell: SceneryCell = _plan.cell(chunk)
	for index: int in cell.boxes.size():
		var box: Transform3D = cell.boxes[index]
		var half: Vector3 = cell.halves[index]
		var reach: float = half.length() + CLEAR_BY
		var into: Transform3D = box.affine_inverse()
		for point: Vector3 in points:
			if point.distance_squared_to(box.origin) > reach * reach:
				continue
			if ((into * point).abs() - half).max(Vector3.ZERO).length() < CLEAR_BY:
				return false
	return true


## What a round fired from `eye` meets first of the ground and what stands on
## it: where, and whether it was something solid. Empty for nothing.
func _fly(eye: Vector3, aim: Vector2) -> Array:
	var from: Vector3 = eye
	for offset: Vector3 in _path(aim):
		var to: Vector3 = eye + offset
		var stood: Dictionary = _far.cast(from, to)
		var land: Vector3 = _ground.cast(from, to if stood.is_empty() else stood["position"])
		if land.is_finite():
			return [land, false]
		if not stood.is_empty():
			return [stood["position"], true]
		from = to
	return []


## The points a round passes, from where it is fired.
static func _path(aim: Vector2) -> PackedVector3Array:
	var way: Vector3 = Basis.from_euler(Vector3(aim.y, aim.x, 0.0)) * Vector3.FORWARD
	var flight: Ballistics = Ballistics.new(Ballistics.launch_direction(way, RIFLE), RIFLE)
	return flight.path_between(0.0, flight.get_end_time())


## Where the runner's eye may be when it has stopped at `eye`.
static func _stands(eye: Vector3) -> Array[Vector3]:
	return [
		eye, eye + Vector3.LEFT * STANDS_OFF, eye + Vector3.RIGHT * STANDS_OFF,
		eye + Vector3.FORWARD * STANDS_OFF, eye + Vector3.BACK * STANDS_OFF,
	]


static func _strays(aim: Vector2, by: float) -> Array[Vector2]:
	return [
		aim, aim + Vector2(by, 0.0), aim - Vector2(by, 0.0), aim + Vector2(0.0, by),
		aim - Vector2(0.0, by),
	]
