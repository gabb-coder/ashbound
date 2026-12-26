extends GutTest
## Which parts of the ground keep the sun off: all that do, and few besides.

const SEED: int = 77
const PARTS: int = ShadeJob.PARTS
const SIDE: int = TerrainTile.SIDE
## The game's own sun, the dusk's, and some from other sides.
const SUNS: Array[Vector3] = [
	Vector3(-0.5504, 0.2001, -0.8106), Vector3(-0.625, 0.122, -0.771), Vector3(0.9, 0.25, 0.1),
	Vector3(0.3, 0.2, 0.93), Vector3(-0.8, 0.15, 0.58),
]
## A place in the shade is looked at from so far above it, m, and by so much
## more for each metre between two heights: what keeps the sun off by less may be
## missing.
const OVER: float = 0.1
const OVER_EACH: float = 0.02


func test_level_ground_shades_nothing() -> void:
	assert_eq(_parts(func(_x: float, _z: float) -> float: return 3.0, SUNS[0]), 0)


func test_a_slope_shades_only_when_it_is_steeper_than_the_sun_is_high() -> void:
	# The sun stands at 11.5 degrees: 0.2 m per metre, seen along its way.
	var way: Vector2 = Vector2(SUNS[0].x, SUNS[0].z).normalized()
	for rise: float in [-0.19, 0.1, 0.5, 2.0]:
		var slope: Callable = func(x: float, z: float) -> float: return -rise * Vector2(x, z).dot(way)
		assert_eq(_parts(slope, SUNS[0]), 0, "%.2f" % rise)
	var away: Callable = func(x: float, z: float) -> float: return 0.4 * Vector2(x, z).dot(way)
	assert_eq(_parts(away, SUNS[0]), ShadeJob.ALL, "wholly turned away")


## Of a dam across the tile only the far side is drawn.
func test_only_the_side_that_is_turned_away_counts() -> void:
	var dam: Callable = func(_x: float, z: float) -> float: return maxf(0.0, 4.0 - absf(z - 12.0))
	# The sun is in the north (-z), so the dam's south side, z 12 to 16, is dark.
	var second_row: int = 0b1111 << PARTS
	assert_eq(_parts(dam, Vector3(0.0, 0.3, -1.0).normalized()), second_row)
	assert_eq(_parts(dam, Vector3(0.0, 0.3, 1.0).normalized()), second_row, "z 8 to 12")


## Wherever hills keep the sun off, the way to the sun goes in through a part
## that is drawn.
func test_no_shade_is_missing() -> void:
	var ground: TerrainGenerator = GroundFixtures.ground(SEED)
	var checked: int = 0
	var drawn: int = 0
	for corner: Vector2 in [Vector2(640, 640), Vector2(-960, 320), Vector2(1280, -1280)]:
		for side: float in [32.0, 64.0, 256.0]:
			var area: Rect2 = Rect2(corner, Vector2.ONE * side)
			var job: HeightJob = TerrainTile.plan(ground, area)
			job.finish()
			for sun: Vector3 in SUNS:
				var shade: ShadeJob = ShadeJob.new(job.get_heights(), side / 32.0, sun.normalized())
				while not shade.step(5):
					pass
				var here: Vector2i = _check(job.get_heights(), side / 32.0, sun.normalized(), shade.parts)
				if here.y > 0:
					fail_test("%s of %.0f m, sun %s: %d in the light" % [corner, side, sun, here.y])
				checked += here.x
				for part: int in PARTS * PARTS:
					drawn += (shade.parts >> part) & 1
	assert_gt(checked, 300, "places in the shade")
	assert_lt(drawn, 9 * SUNS.size() * 16 * 2 / 3, "parts")


## How many points of a tile lie in the shade, and how many of those would be
## in the light if only `parts` were there.
func _check(heights: PackedFloat32Array, spacing: float, sun: Vector3, parts: int) -> Vector2i:
	var found: Vector2i = Vector2i.ZERO
	var flat: Vector2 = Vector2(sun.x, sun.z)
	var stride: Vector2 = flat.normalized() * 0.25
	var climb: float = 0.25 * spacing * sun.y / flat.length()
	for z: int in range(1, TerrainTile.QUADS, 3):
		for x: int in range(1, TerrainTile.QUADS, 3):
			var at: Vector2 = Vector2(x, z)
			var ray: float = _height(heights, at) + OVER + OVER_EACH * spacing
			while true:
				at += stride
				ray += climb
				if minf(at.x, at.y) < 0.0 or maxf(at.x, at.y) >= TerrainTile.QUADS:
					break
				if _height(heights, at) > ray:
					found.x += 1
					# It went in somewhere on the last bit of its way.
					var last: Vector2 = at - stride
					found.y += int(not (_has(parts, at) or _has(parts, last)))
					break
	return found


func _has(parts: int, at: Vector2) -> bool:
	var part: Vector2i = Vector2i((at.clampf(0.0, TerrainTile.QUADS - 0.01) / ShadeJob.QUADS).floor())
	return parts & (1 << (part.y * PARTS + part.x)) != 0


func _height(heights: PackedFloat32Array, at: Vector2) -> float:
	var x: int = floori(at.x)
	var z: int = floori(at.y)
	var row: int = (z + TerrainTile.BORDER) * SIDE + x + TerrainTile.BORDER
	var share: Vector2 = at - Vector2(x, z)
	# Squares are split from (x + 1, z) to (x, z + 1).
	if share.x + share.y <= 1.0:
		var corner: float = heights[row]
		return corner + (heights[row + 1] - corner) * share.x + (heights[row + SIDE] - corner) * share.y
	var far: float = heights[row + SIDE + 1]
	return (
		far + (heights[row + SIDE] - far) * (1.0 - share.x) + (heights[row + 1] - far) * (1.0 - share.y)
	)


func _parts(height: Callable, sun: Vector3) -> int:
	var heights: PackedFloat32Array = PackedFloat32Array()
	for z: int in SIDE:
		for x: int in SIDE:
			heights.append(height.call(float(x - TerrainTile.BORDER), float(z - TerrainTile.BORDER)))
	var job: ShadeJob = ShadeJob.new(heights, 1.0, sun)
	while not job.step(4):
		pass
	return job.parts
