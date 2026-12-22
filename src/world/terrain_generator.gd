class_name TerrainGenerator
extends RefCounted
## The height of the ground at any point of the world, worked out from the
## seed alone. Every peer works it out for itself and gets the same ground,
## bit for bit, whatever it runs on.
##
## That holds only while heights come from FastNoiseLite, + - * /, sqrt,
## floor, maxf and smoothstep. sin, cos, exp and pow give slightly different
## results on different platforms: keep them out of height_at.
##
## All positions are canonical. The ground people stand on is not the smooth
## height_at but flat triangles between its values at whole metres, each
## square metre split along the diagonal from (x + 1, z) to (x, z + 1), as
## HeightMapShape3D splits it. ground_height, ground_normal and cast work on
## those triangles, so they agree with the collision of a loaded chunk.

## Mixed into the seed, so that each kind of relief has its own.
const RIDGE_SEED_FACTOR: int = 31
const RIDGE_SEED_OFFSET: int = 7919
const BUMP_SEED_FACTOR: int = 17
const BUMP_SEED_OFFSET: int = 104729
const SEED_MASK: int = 0x7FFFFFFF
## Each noise is moved by up to this far along x and z, whole m, by its seed.
## At certain regular points a noise has the same value whatever its seed, so
## without this all worlds would have summits in the same places.
const LARGEST_MOVE: int = 4096

var settings: TerrainSettings
var ground_seed: int

var _hills: FastNoiseLite
var _ridges: FastNoiseLite
var _bumps: FastNoiseLite
# The settings height_at reads for every sample.
var _pad_west: float
var _pad_east: float
var _pad_north: float
var _pad_south: float
var _blend: float
var _hill_height: float
var _ridge_height: float
var _bump_height: float
var _rim_start: float
var _rim_end: float
var _rim_height: float


func _init(with_settings: TerrainSettings, with_seed: int) -> void:
	settings = with_settings
	ground_seed = with_seed
	_hills = _noise(
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM,
		settings.hill_wavelength, settings.hill_octaves, with_seed
	)
	_ridges = _noise(
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_RIDGED,
		settings.ridge_wavelength, settings.ridge_octaves,
		with_seed * RIDGE_SEED_FACTOR + RIDGE_SEED_OFFSET
	)
	_ridges.fractal_lacunarity = settings.ridge_layer_ratio
	_bumps = _noise(
		FastNoiseLite.TYPE_SIMPLEX, FastNoiseLite.FRACTAL_FBM,
		settings.bump_wavelength, settings.bump_octaves,
		with_seed * BUMP_SEED_FACTOR + BUMP_SEED_OFFSET
	)
	_pad_west = settings.pad.position.x
	_pad_east = settings.pad.end.x
	_pad_north = settings.pad.position.y
	_pad_south = settings.pad.end.y
	_blend = settings.blend
	_hill_height = settings.hill_height
	_ridge_height = settings.ridge_height
	_bump_height = settings.bump_height
	_rim_start = settings.rim_start
	_rim_end = settings.rim_end
	_rim_height = settings.rim_height


## Height of the smooth ground at (x, z), m. Exactly 0 on the pad.
func height_at(x: float, z: float) -> float:
	var off_x: float = maxf(_pad_west - x if x < _pad_west else x - _pad_east, 0.0)
	var off_z: float = maxf(_pad_north - z if z < _pad_north else z - _pad_south, 0.0)
	var share: float = smoothstep(0.0, _blend, sqrt(off_x * off_x + off_z * off_z))
	if share == 0.0:
		return 0.0
	var from_centre: float = sqrt(x * x + z * z)
	var rim: float = 0.0
	if from_centre > _rim_start:
		# The relief gives way to the wall, so that no hill makes a ramp up it.
		rim = smoothstep(_rim_start, _rim_end, from_centre)
		share *= 1.0 - rim
	var crest: float = maxf(_ridges.get_noise_2d(x, z), 0.0)
	return (
		share * (
			_hills.get_noise_2d(x, z) * _hill_height
			+ share * crest * crest * crest * _ridge_height
			+ _bumps.get_noise_2d(x, z) * _bump_height
		)
		+ rim * rim * _rim_height
	)


## Height of the ground underfoot at (x, z), m.
func ground_height(x: float, z: float) -> float:
	var west: float = floorf(x)
	var north: float = floorf(z)
	var u: float = x - west
	var v: float = z - north
	var north_east: float = height_at(west + 1.0, north)
	var south_west: float = height_at(west, north + 1.0)
	if u + v <= 1.0:
		var north_west: float = height_at(west, north)
		return north_west + (north_east - north_west) * u + (south_west - north_west) * v
	var south_east: float = height_at(west + 1.0, north + 1.0)
	return (
		south_east + (south_west - south_east) * (1.0 - u) + (north_east - south_east) * (1.0 - v)
	)


## Which way the ground underfoot faces at (x, z), a unit vector.
func ground_normal(x: float, z: float) -> Vector3:
	var west: float = floorf(x)
	var north: float = floorf(z)
	var north_east: float = height_at(west + 1.0, north)
	var south_west: float = height_at(west, north + 1.0)
	if x - west + z - north <= 1.0:
		var north_west: float = height_at(west, north)
		return Vector3(north_west - north_east, 1.0, north_west - south_west).normalized()
	var south_east: float = height_at(west + 1.0, north + 1.0)
	return Vector3(south_west - south_east, 1.0, north_east - south_east).normalized()


## Works out rows `first_row` up to but not including `end_row` of a square
## grid of heights, `side` samples each way and `spacing` m apart, whose first
## sample is at `origin` (x and z). Returns `out` with them in it, row by row
## along z; it must hold side × side values. A caller that keeps the array
## lets go of it first, or every value written copies all of it.
func fill_rows(
	out: PackedFloat32Array, side: int, first_row: int, end_row: int, origin: Vector2,
	spacing: float
) -> PackedFloat32Array:
	var index: int = first_row * side
	for row: int in range(first_row, end_row):
		var z: float = origin.y + row * spacing
		for column: int in side:
			out[index] = height_at(origin.x + column * spacing, z)
			index += 1
	return out


## Where the straight line from `from` to `to` first goes down into the
## ground, or INF. Like the collision of a chunk it lets a line that starts
## below the ground out of it.
func cast(from: Vector3, to: Vector3) -> Vector3:
	return TerrainRay.cast(self, from, to)


## Share of rock showing on ground that faces `normal` (a unit vector): 0 for
## all soil to 1 for all rock.
func rock_share(normal: Vector3) -> float:
	var full: float = cos(deg_to_rad(settings.rock_slope_full))
	var start: float = cos(deg_to_rad(settings.rock_slope_start))
	return 1.0 - smoothstep(full, start, normal.y)


## What ground that faces `normal` (a unit vector) is made of, underfoot and
## to a round: whichever there is more of.
func surface_for(normal: Vector3) -> SurfaceMaterial:
	return settings.rock if rock_share(normal) > 0.5 else settings.soil


static func _noise(
	type: FastNoiseLite.NoiseType, fractal: FastNoiseLite.FractalType, wavelength: float,
	octaves: int, noise_seed: int
) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = type
	noise.fractal_type = fractal
	noise.fractal_octaves = octaves
	noise.frequency = 1.0 / wavelength
	noise.seed = noise_seed & SEED_MASK
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = noise.seed
	noise.offset = Vector3(draw.randi() % LARGEST_MOVE, draw.randi() % LARGEST_MOVE, 0.0)
	return noise
