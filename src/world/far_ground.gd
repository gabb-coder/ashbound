class_name FarGround
extends RefCounted
## The ground this peer has no collision for: everything outside the chunks
## it has loaded. A ray that leaves the loaded chunks is worked out here
## against the height function itself, so a hill far from every player stops
## a round and hides a sound on every peer alike.
##
## Whoever streams the chunks makes one and gives it to WorldRay.

## A run of unloaded ground is followed this far into the loaded ground to
## either side, m, so that rounding leaves no gap to slip through between.
const OVERLAP: float = 0.05

var generator: TerrainGenerator
## What a ray that meets this ground reports as its collider.
var collider: Object

## Tells whether a chunk (Vector2i) has collision here now.
var _has_chunk: Callable


## `has_chunk` takes a chunk's coordinates and returns whether it is loaded.
## The pad is never asked about: its ground is always in the scene.
func _init(with_generator: TerrainGenerator, reports: Object, has_chunk: Callable) -> void:
	generator = with_generator
	collider = reports
	_has_chunk = has_chunk


## Whether the whole way from `from` to `to` (canonical) lies over the pad.
func is_over_pad(from: Vector3, to: Vector3) -> bool:
	var pad: Rect2 = generator.settings.pad
	return pad.has_point(Vector2(from.x, from.z)) and pad.has_point(Vector2(to.x, to.z))


## Where the line from `from` to `to` (canonical) first goes down into
## ground that is not loaded, or INF.
func cast(from: Vector3, to: Vector3) -> Vector3:
	var way: Vector3 = to - from
	var coord: Vector2i = TerrainSettings.chunk_at(from.x, from.z)
	var at: float = 0.0
	# Where the run of unloaded chunks it is in began; negative outside one.
	var began: float = -1.0
	while at < 1.0:
		if _is_missing(coord):
			began = at if began < 0.0 else began
		elif began >= 0.0:
			var met: Vector3 = _cast_run(from, to, began, at)
			if met.is_finite():
				return met
			began = -1.0
		var out_x: float = _leaves_at(from.x, way.x, coord.x)
		var out_z: float = _leaves_at(from.z, way.z, coord.y)
		at = maxf(at, minf(out_x, out_z))
		if out_x <= out_z:
			coord.x += 1 if way.x > 0.0 else -1
		else:
			coord.y += 1 if way.z > 0.0 else -1
	return _cast_run(from, to, began, 1.0) if began >= 0.0 else Vector3.INF


func _is_missing(coord: Vector2i) -> bool:
	return not generator.settings.is_pad(coord) and not _has_chunk.call(coord)


## Casts the piece of the line from share `began` to share `ended` of it.
func _cast_run(from: Vector3, to: Vector3, began: float, ended: float) -> Vector3:
	var overlap: float = OVERLAP / maxf(from.distance_to(to), OVERLAP)
	return generator.cast(
		from.lerp(to, maxf(began - overlap, 0.0)), from.lerp(to, minf(ended + overlap, 1.0))
	)


## The share of its way at which a line that starts at `from` and goes `way`
## along one axis leaves chunk `index` of that axis; INF if it never does.
static func _leaves_at(from: float, way: float, index: int) -> float:
	if way == 0.0:
		return INF
	return ((index + 1 if way > 0.0 else index) * TerrainSettings.CHUNK_SIZE - from) / way
