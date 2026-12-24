class_name FarmRoof
extends RefCounted
## The roof over the kitchen at Cold Acre, over its two solids: rows of clay
## tiles outside, boards, rafters and ties inside, and the end towards the
## bedroom torn off and burnt.

const WALL_X: float = FarmHouse.WALL_X
const RIDGE_Z: float = FarmHouse.RIDGE_Z
const DARK: Color = FarmHouse.DARK
## Rafters, every so many m, m thick and deep.
const RAFTER_STEP: float = 0.62
const RAFTER: Vector2 = Vector2(0.07, 0.13)
## A tile covers this much, across and down the slope, m.
const TILE: Vector2 = Vector2(0.24, 0.31)
## One in so many has slipped away.
const TILES_GONE: float = 0.035
## The rows reach this far out over the west gable, m, and are so thick, m.
const OVERHANG: float = 0.08
const TILE_THICK: float = 0.024
## The board that closes the gable between the tiles and the boards under
## them, m thick, and how far it goes up between the tiles, m.
const BARGE: float = 0.03
const BARGE_RISE: float = 0.005

var _plan: FarmPlan
var _wood: FarmMesh
var _tiles: FarmMesh


func _init(plan: FarmPlan, wood: FarmMesh, tiles: FarmMesh) -> void:
	_plan = plan
	_wood = wood
	_tiles = tiles


func build() -> void:
	for slope: String in ["House/Roof/North", "House/Roof/South"]:
		_build_slope(slope)
	_build_ridge()


## One side of the roof: tiles outside, boards and rafters inside. Towards the
## bedroom it is torn, and its ends are burnt.
func _build_slope(path: String) -> void:
	var at: Transform3D = _plan.frame(path)
	var size: Vector3 = _plan.size(path)
	# Down the slope, and out of it.
	var out: Vector3 = at.basis.y
	var down: Vector3 = at.basis.z if at.basis.z.y < 0.0 else -at.basis.z
	var ridge: Vector3 = at.origin - down * size.z * 0.5
	var west: float = ridge.x - size.x * 0.5
	var skin_y: float = size.y * 0.5
	var length: float = size.z
	var rng: RandomNumberGenerator = _wood.rng
	# Boards along the house, over the rafters.
	var run: float = 0.0
	_wood.ash = 0.0
	while run < length - 0.02:
		var wide: float = minf(0.21, length - run)
		var from: Vector3 = ridge + down * (run + wide * 0.5) - out * (skin_y - 0.03)
		var end: float = size.x + rng.randf_range(-0.2, 0.2) + maxf(rng.randfn(0.0, 0.3), 0.0)
		_wood.tint = DARK * rng.randf_range(0.75, 1.0)
		var cut: float = size.x - rng.randf_range(0.35, 0.7)
		from.x = west
		_wood.board(from, from + Vector3.RIGHT * cut, wide - 0.006, 0.02, down, Vector2.ZERO, [2, 3])
		_wood.board(
			from + Vector3.RIGHT * cut, from + Vector3.RIGHT * end, wide - 0.006, 0.02, down, Vector2(0.2, 1.0), [3]
		)
		run += wide
	var count: int = int((size.x + 0.5) / RAFTER_STEP)
	for index: int in count:
		var x: float = west + 0.25 + index * RAFTER_STEP
		var is_open: bool = x > WALL_X + 0.1
		var foot: Vector3 = ridge - out * (skin_y - 0.02 + RAFTER.y * 0.5)
		foot.x = x
		_wood.tint = DARK * rng.randf_range(0.7, 0.95)
		var reach: float = length - 0.35 if not is_open else rng.randf_range(0.9, 2.2)
		_wood.board(
			foot, foot + down * reach, RAFTER.x, RAFTER.y, Vector3.RIGHT,
			Vector2(0.45, 1.0) if is_open else Vector2.ZERO, [3],
		)
	_close_gable(ridge + out * (skin_y + BARGE_RISE), down * length, out * (size.y - 0.005), west)
	_lay_tiles(ridge + out * skin_y, down, out, west, Vector2(size.x, length))


## The board along one slope of the west gable, from the ridge `down`, `deep`
## down from its upper edge: seen from the west, from below and at the eaves.
func _close_gable(ridge: Vector3, down: Vector3, deep: Vector3, west: float) -> void:
	_wood.tint = DARK * 0.9
	var a: Vector3 = Vector3(west - BARGE, ridge.y, ridge.z)
	var b: Vector3 = a + down
	var c: Vector3 = b - deep
	var d: Vector3 = a - deep
	var thick: Vector3 = Vector3.RIGHT * BARGE
	var uv: Vector2 = Vector2(FarmMesh.PLANK * 1.1, 0.0)
	var none: Vector4 = Vector4.ZERO
	# Its grain runs down the slope.
	if down.z > 0.0:
		_wood.quad(a, b, c, d, uv, none, deep.normalized())
		_wood.quad(d, c, c + thick, d + thick, uv, none, Vector3.RIGHT)
		_wood.quad(b, b + thick, c + thick, c, uv, none, Vector3.RIGHT)
	else:
		_wood.quad(b, a, d, c, uv, none, deep.normalized())
		_wood.quad(c, d, d + thick, c + thick, uv, none, Vector3.RIGHT)
		_wood.quad(b + thick, b, c, c + thick, uv, none, Vector3.RIGHT)


func _lay_tiles(ridge: Vector3, down: Vector3, out: Vector3, west: float, size: Vector2) -> void:
	var rng: RandomNumberGenerator = _tiles.rng
	var rows: int = ceili(size.y / TILE.y)
	for row: int in rows:
		# Torn off in steps toward the bedroom.
		var end: float = size.x + rng.randf_range(-0.55, 0.12)
		var x: float = -0.06 if row % 2 == 0 else -0.06 - TILE.x * 0.5
		while x < end:
			var is_outermost: bool = x < 0.0
			var top: Vector3 = ridge + down * (row * TILE.y)
			top.x = west + maxf(x, -OVERHANG)
			var wide: float = x + TILE.x - maxf(x, -OVERHANG)
			x += TILE.x
			if rng.randf() < TILES_GONE and row > 0:
				continue
			_tiles.tint = Color(1.0, rng.randf_range(0.88, 1.0), rng.randf_range(0.85, 1.0)) * rng.randf_range(0.62, 1.0)
			_tiles.ash = rng.randf_range(0.55, 0.85)
			_tiles.burn = smoothstep(size.x - 1.6, size.x, x) * rng.randf_range(0.5, 0.95)
			var lift: float = 0.034 + rng.randf_range(0.0, 0.012)
			var turn: Vector3 = Vector3.RIGHT * rng.randf_range(-0.008, 0.008)
			var a: Vector3 = top + out * 0.006
			var b: Vector3 = a + Vector3.RIGHT * (wide - 0.007)
			var c: Vector3 = b + down * (TILE.y + 0.03) + out * lift + turn
			var d: Vector3 = a + down * (TILE.y + 0.03) + out * lift + turn
			var under: Vector3 = out * TILE_THICK
			var uv: Vector2 = Vector2(rng.randf(), rng.randf()) * 4.0
			# Only some lie so that one sees how thick they are.
			var shows_edge: bool = row == rows - 1 or rng.randf() < 0.35 or is_outermost
			var is_seen_from_east: bool = down.z < 0.0
			if is_seen_from_east:
				# Seen from the north, west is to the right.
				_tiles.quad(b, a, d, c, uv)
				if shows_edge:
					_tiles.quad(c, d, d - under, c - under, uv)
				if is_outermost:
					_tiles.quad(d, a, a - under, d - under, uv)
					_tiles.quad(a - under, b - under, c - under, d - under, uv)
			else:
				_tiles.quad(a, b, c, d, uv)
				if shows_edge:
					_tiles.quad(d, c, c - under, d - under, uv)
				if is_outermost:
					# Out over the gable: seen from below, and from the west.
					_tiles.quad(a, d, d - under, a - under, uv)
					_tiles.quad(b - under, a - under, d - under, c - under, uv)
	_tiles.burn = 0.0


func _build_ridge() -> void:
	var slope: Vector3 = _plan.size("House/Roof/North")
	var middle: Vector3 = _plan.frame("House/Roof/North").origin
	var west: float = middle.x - slope.x * 0.5
	var top: float = _plan.frame("House/Roof/North").origin.y + slope.z * 0.5 * 0.5928 + slope.y * 0.5 * 0.8053
	_wood.tint = DARK * 0.8
	_wood.ash = 0.0
	_wood.board(
		Vector3(west, top - 0.32, RIDGE_Z), Vector3(WALL_X, top - 0.32, RIDGE_Z), 0.08, 0.2, Vector3.BACK
	)
	_wood.board(
		Vector3(WALL_X, top - 0.32, RIDGE_Z), Vector3(WALL_X + 1.35, top - 0.34, RIDGE_Z), 0.08, 0.2,
		Vector3.BACK, Vector2(0.4, 1.0),
	)
	# A tie across every other pair.
	for index: int in 6:
		var x: float = west + 0.25 + (index * 2 + 1) * RAFTER_STEP
		_wood.board(Vector3(x + 0.07, 3.55, -10.0), Vector3(x + 0.07, 3.55, -6.0), 0.12, 0.045, Vector3.UP)
	var x: float = west - OVERHANG
	while x < west + slope.x - 0.35:
		_tiles.ash = 0.8
		_tiles.tint = Color.WHITE * _tiles.rng.randf_range(0.7, 0.95)
		var rows: Array[PackedVector3Array] = []
		for end: int in 2:
			var row: PackedVector3Array = PackedVector3Array()
			for step: int in 6:
				var angle: float = lerpf(-1.25, 1.25, step / 5.0)
				var radius: float = 0.14 + 0.012 * end
				row.append(Vector3(x + end * 0.4, top - 0.06 + cos(angle) * radius, RIDGE_Z + sin(angle) * radius))
			rows.append(row)
		# Seen from within only at the gable and where the roof is torn.
		_tiles.skin(rows, x < west or x > WALL_X - 0.8)
		x += 0.37
