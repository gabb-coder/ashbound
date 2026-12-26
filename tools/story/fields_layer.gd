class_name FieldsLayer
extends RefCounted
## Turns lines and spots on a map into a SceneryArrangement that lies on the
## land (lay_fields.gd). Metres and degrees throughout.

## The length of one piece of a wall.
const PIECE: float = 4.0
## How each piece of a wall stands, by its letter in the wall's pattern; any
## other letter is a gap. Low enough to be stepped on nowhere but where it
## has fallen.
const WALLS: Dictionary[String, StringName] = {
	"W": &"field_wall", "L": &"field_wall_low", "R": &"field_wall_tumbled", "E": &"field_wall_end",
	"H": &"hedge_laid", "B": &"hedge_burnt", "F": &"rail_fence", "D": &"rail_fence_down",
	"P": &"fence_posts",
}
## How high and how thick each is, where the wall does not say.
const MEASURES: Dictionary[String, Vector2] = {
	"W": Vector2(1.0, 0.55), "L": Vector2(0.72, 0.55), "R": Vector2(0.28, 1.4),
	"E": Vector2(1.0, 0.55), "H": Vector2(1.0, 0.5), "B": Vector2(0.28, 0.7),
	"F": Vector2(1.15, 0.16), "D": Vector2(0.24, 1.0), "P": Vector2(1.1, 0.12),
}
## What stands in its place where a wall would cross from one chunk into the
## next, which nothing solid of the plan's may: there it has fallen.
const FALLEN: Dictionary[String, String] = {
	"W": "R", "L": "R", "E": "R", "H": "B", "F": "D", "P": "D",
}
## Which way the wind has blown the ash, how far behind a wall its drift
## begins, and every how many whole pieces of a wall have one.
const LEE: Vector2 = Vector2(0.97, 0.24)
const DRIFT_OUT: float = 1.3
const DRIFT_EVERY: int = 3
## The slope under a thing is measured this far to each side of it.
const SLOPE_REACH: float = 0.8
## And under a patch of a field at this share of its length and width.
const FIT: float = 0.36

## Whether this goes into the plan of the land (SceneryLayout.fixed), chunk by
## chunk, and not into a place of its own.
var is_planned: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _land: TerrainGenerator
var _origin: Vector2
## The height of the arrangement's own (0, 0).
var _level: float
var _made: SceneryArrangement = SceneryArrangement.new()


func _init(terrain: TerrainSettings, sites: SiteLayout, origin: Vector2) -> void:
	_land = TerrainGenerator.new(terrain, sites.world_seed, sites)
	_origin = origin
	_level = _land.ground_height(origin.x, origin.y)
	rng.seed = hash(origin)


## A module on the ground, standing upright; with `lies` it is tipped as the
## ground is. `more`: burn, high (over the ground), tilt (Vector2), seed.
func put(
	module: StringName, x: float, z: float, yaw: float = 0.0, size: Vector3 = Vector3.ONE,
	lies: bool = false, more: Dictionary = {}
) -> void:
	var tilt: Vector2 = more.get("tilt", Vector2.ZERO)
	if lies:
		tilt += _slope(Vector2(x, z), yaw)
	_note(module, Vector3(x, more.get("high", 0.0), z), yaw, size, tilt, more)


## A whole recipe. `is_loose`: each of its pieces is let down onto the ground
## under it and written down by itself, for a place on a slope that is no site
## of the plan's. `more`: is_old (SceneryEntry.is_old), and for a loose one
## `instead`, the modules that others stand in for (&"" for none).
func recipe(
	kind: StringName, x: float, z: float, yaw: float, from_seed: int, is_loose: bool = false,
	more: Dictionary = {}
) -> void:
	if not is_loose:
		_note(
			kind, Vector3(x, 0.0, z), yaw, Vector3.ONE, Vector2.ZERO, more.merged({"seed": from_seed})
		)
		return
	var foot: Vector3 = Vector3(_origin.x + x, _level + _height(Vector2(x, z)), _origin.y + z)
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), foot)
	for piece: SceneryPiece in SceneryFooting.settle(
		SceneryRecipes.make(kind, from_seed, more.get("is_old", false)), frame, _land
	):
		var module: StringName = more.get("instead", {}).get(piece.module, piece.module)
		if module == &"":
			continue
		var stood: Transform3D = frame * piece.at
		var at: Vector2 = Vector2(stood.origin.x, stood.origin.z) - _origin
		var facing: Vector3 = stood.basis.get_euler()
		_note(
			module, Vector3(at.x, stood.origin.y - _level - _height(at), at.y),
			rad_to_deg(facing.y), piece.size,
			Vector2(rad_to_deg(facing.x), rad_to_deg(facing.z)),
			{"seed": piece.variety, "burn": piece.burn}
		)


## A wall, a hedge or a fence through `points`, one letter of `pattern` to
## each four metres and over again: "WWLR." is eight metres whole, four low,
## four fallen, four gone.
func wall(points: PackedVector2Array, pattern: String, drifts: bool = true, high: float = 0.0) -> void:
	var number: int = 0
	var whole: int = 0
	for corner: int in points.size() - 1:
		var long: float = points[corner].distance_to(points[corner + 1])
		var count: int = maxi(roundi(long / PIECE), 1)
		for index: int in count:
			var letter: String = pattern[number % pattern.length()]
			number += 1
			if not WALLS.has(letter):
				continue
			var from: Vector2 = points[corner].lerp(points[corner + 1], float(index) / count)
			var to: Vector2 = points[corner].lerp(points[corner + 1], float(index + 1) / count)
			if is_planned and FALLEN.has(letter) and _crosses(from, to):
				letter = FALLEN[letter]
			_length_of_wall(letter, from, to, high)
			whole += int(letter in ["W", "H"])
			if drifts and letter in ["W", "H"] and whole % DRIFT_EVERY == 0:
				_drift(from.lerp(to, rng.randf_range(0.35, 0.65)))


## Worked ground: `columns` by `rows` patches of a module that lies on it, each
## `step` from the next, all turned the same way.
func patch(
	module: StringName, middle: Vector2, yaw: float, columns: int, rows: int, step: Vector2,
	size: Vector3, missing: Array[int] = []
) -> void:
	var along: Vector2 = Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw)))
	var over: Vector2 = Vector2(-along.y, along.x)
	for index: int in columns * rows:
		if index in missing:
			continue
		var column: float = index % columns - (columns - 1) * 0.5
		var row: float = floorf(index / float(columns)) - (rows - 1) * 0.5
		var at: Vector2 = middle + along * (column * step.x) + over * (row * step.y)
		_fit(module, at, yaw, size)


## Flat things as large as a room lie on the whole of the ground under them.
func _fit(module: StringName, at: Vector2, yaw: float, size: Vector3) -> void:
	var x: Vector2 = Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw))) * size.x * FIT
	var z: Vector2 = Vector2(-x.y, x.x).normalized() * size.z * FIT
	var ends: Vector4 = Vector4(_height(at + x), _height(at - x), _height(at + z), _height(at - z))
	var tilt: Vector2 = Vector2(
		-rad_to_deg(atan2(ends.z - ends.w, 2.0 * z.length())),
		rad_to_deg(atan2(ends.x - ends.y, 2.0 * x.length()))
	)
	var high: float = (ends.x + ends.y + ends.z + ends.w) / 4.0 - _height(at)
	_note(module, Vector3(at.x, high * 0.5, at.y), yaw, size, tilt, {"burn": 0.2})


## Burnt trees that somebody planted in a row, long gone wild: `count` of them
## round `middle`, `half` long and wide, turned by `yaw`.
func belt(
	middle: Vector2, half: Vector2, yaw: float, count: int, low: float, high: float
) -> void:
	var along: Vector2 = Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw)))
	for index: int in count:
		var share: float = (index + rng.randf_range(0.2, 0.8)) / count * 2.0 - 1.0
		var side: float = (1.0 if index % 2 == 0 else -1.0) * rng.randf_range(0.3, 1.0)
		var at: Vector2 = middle + along * share * half.x + along.orthogonal() * side * half.y
		var tall: float = rng.randf_range(low, high)
		snag(at.x, at.y, tall)


func snag(x: float, z: float, high: float) -> void:
	var thick: float = lerpf(0.3, 0.54, clampf((high - 6.0) / 7.0, 0.0, 1.0))
	put(
		&"snag" if rng.randf() < 0.8 else &"snag_split", x, z, rng.randf_range(0.0, 360.0),
		Vector3(thick, high, thick), false, {"burn": 0.9}
	)


func write(path: String) -> int:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	print("%s: %d things" % [path, _made.entries.size()])
	return ResourceSaver.save(_made, path)


## Its two ends on the ground, and as long up the slope as it is on the map.
func _length_of_wall(letter: String, from: Vector2, to: Vector2, high: float) -> void:
	var middle: Vector2 = (from + to) * 0.5
	var ends: Vector2 = Vector2(_height(from), _height(to))
	var way: Vector2 = to - from
	var pitch: float = rad_to_deg(atan((ends.y - ends.x) / way.length()))
	var long: float = Vector2(way.length(), ends.y - ends.x).length()
	var measure: Vector2 = MEASURES[letter]
	var tall: float = high if high > 0.0 and letter in ["W", "E"] else measure.x
	_note(
		WALLS[letter],
		Vector3(middle.x, (ends.x + ends.y) * 0.5 - _height(middle), middle.y),
		rad_to_deg(-way.angle()), Vector3(long, tall, measure.y), Vector2(0.0, pitch), {}
	)


func _crosses(from: Vector2, to: Vector2) -> bool:
	var thick: Vector2 = Vector2.ONE * MEASURES["W"].y * 0.5
	var low: Vector2 = (from.min(to) - thick + _origin) / TerrainSettings.CHUNK_SIZE
	var high: Vector2 = (from.max(to) + thick + _origin) / TerrainSettings.CHUNK_SIZE
	return low.floor() != high.floor()


func _drift(at: Vector2) -> void:
	var out: Vector2 = at + LEE * DRIFT_OUT
	put(
		&"ash_drift", out.x, out.y, rad_to_deg(-LEE.angle()) + rng.randf_range(-6.0, 6.0),
		Vector3(rng.randf_range(2.0, 2.8), rng.randf_range(0.12, 0.2), rng.randf_range(1.0, 1.5)),
		true
	)


## How a thing that is turned by `yaw` lies on the ground, as
## SceneryEntry.tilt_deg.
func _slope(at: Vector2, yaw: float) -> Vector2:
	var x: Vector2 = Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw))) * SLOPE_REACH
	var z: Vector2 = Vector2(-x.y, x.x)
	return Vector2(
		-rad_to_deg(atan((_height(at + z) - _height(at - z)) / (2.0 * SLOPE_REACH))),
		rad_to_deg(atan((_height(at + x) - _height(at - x)) / (2.0 * SLOPE_REACH)))
	)


func _note(
	kind: StringName, at: Vector3, yaw: float, size: Vector3, tilt: Vector2, more: Dictionary
) -> void:
	var entry: SceneryEntry = SceneryEntry.new()
	entry.kind = kind
	entry.building = more.get("building")
	entry.at = at.snappedf(0.001)
	entry.yaw_deg = snappedf(wrapf(yaw, -180.0, 180.0), 0.1)
	entry.tilt_deg = tilt.snappedf(0.1)
	entry.size = size.snappedf(0.01)
	entry.is_old = more.get("is_old", false)
	entry.from_seed = more.get("seed", rng.randi() % 24)
	entry.burn = snappedf(more.get("burn", rng.randf_range(0.25, 0.7)), 0.01)
	_made.entries.append(entry)


func _height(at: Vector2) -> float:
	return _land.ground_height(_origin.x + at.x, _origin.y + at.y) - _level
