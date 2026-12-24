class_name SupplyBoxFigure
extends Node3D
## The box on the ledge: planks painted long ago, corner irons, webbing, on
## two skids; open, ammunition to one side and dressings to the other; and the
## parachute it came down on, gone slack behind it, its lines still tied.

const BODY: Vector3 = Vector3(1.24, 0.5, 0.74)
const PAINT: Color = Color(0.33, 0.42, 0.36)
const RAW: Color = Color(0.62, 0.52, 0.4)
const IRON: Color = Color(0.2, 0.19, 0.18)
const WEB: Color = Color(0.16, 0.15, 0.11)
const SILK: Color = Color(0.56, 0.53, 0.46)
const LINEN: Color = Color(0.62, 0.59, 0.52)
## Where the middle of the parachute lies, and how far it spreads, m.
const SPREAD_AT: Vector3 = Vector3(0.5, 0.0, 2.0)
const SPREAD: Vector2 = Vector2(1.75, 1.1)

@export var timber: Material
@export var ware: Material
@export var cloth: Material
## How the ground falls away from the box, m for each m of x and of z: the
## parachute lies on it.
@export var ground_slope: Vector2 = Vector2.ZERO
## Not drawn further than this, m: the parachute from the farm, the small
## things from near by.
@export var seen_to: float = 260.0
@export var small_seen_to: float = 90.0

var _wood: FarmMesh = FarmMesh.new(91)
var _iron: FarmMesh = FarmMesh.new(92)
var _cloth: FarmMesh = FarmMesh.new(93)


func _ready() -> void:
	_build_box()
	_open_lid()
	_fill()
	_drop_parachute()
	_wood.place(self, "Box", timber).visibility_range_end = seen_to
	_iron.place(self, "Fittings", ware).visibility_range_end = small_seen_to
	_cloth.place(self, "Cloth", cloth).visibility_range_end = seen_to


func _build_box() -> void:
	_wood.ash = 0.35
	for x: float in [-0.42, 0.42]:
		_wood.tint = RAW * 0.8
		_wood.board(Vector3(x, 0.035, -0.46), Vector3(x, 0.035, 0.46), 0.11, 0.09, Vector3.RIGHT)
	var low: float = 0.08
	for row: int in 3:
		var y: float = low + (row + 0.5) * BODY.y / 3.0
		for side: float in [-1.0, 1.0]:
			_wood.tint = PAINT * _wood.rng.randf_range(0.82, 1.08)
			_wood.board(Vector3(-BODY.x * 0.5, y, side * BODY.z * 0.5), Vector3(BODY.x * 0.5, y, side * BODY.z * 0.5), BODY.y / 3.0 - 0.006, 0.025, Vector3.UP)
			_wood.tint = PAINT * _wood.rng.randf_range(0.82, 1.08)
			_wood.board(Vector3(side * BODY.x * 0.5, y, -BODY.z * 0.5), Vector3(side * BODY.x * 0.5, y, BODY.z * 0.5), BODY.y / 3.0 - 0.006, 0.025, Vector3.UP)
	# Battens up its long sides, and the floor inside.
	for x: float in [-0.36, 0.36]:
		for side: float in [-1.0, 1.0]:
			_wood.tint = PAINT * 0.9
			_wood.board(Vector3(x, low, side * (BODY.z * 0.5 + 0.024)), Vector3(x, low + BODY.y, side * (BODY.z * 0.5 + 0.024)), 0.09, 0.025, Vector3.RIGHT)
	_wood.tint = RAW * 0.45
	_wood.ash = 0.0
	_wood.box(Vector3(0.0, 0.2, 0.0), Vector3(BODY.x - 0.03, 0.2, BODY.z - 0.03))
	_iron.ash = 0.2
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for y: float in [low + 0.05, low + BODY.y - 0.05]:
				_iron.tint = IRON * _iron.rng.randf_range(0.8, 1.3)
				_iron.box(Vector3(x * (BODY.x * 0.5 - 0.035), y, z * (BODY.z * 0.5 + 0.014)), Vector3(0.12, 0.07, 0.006))
				_iron.box(Vector3(x * (BODY.x * 0.5 + 0.014), y, z * (BODY.z * 0.5 - 0.035)), Vector3(0.006, 0.07, 0.12))


## Back on its hinges, as far as the straps let it.
func _open_lid() -> void:
	var hinge: Vector3 = Vector3(0.0, 0.58, BODY.z * 0.5 + 0.03)
	var up: Vector3 = Vector3(0.0, 0.95, 0.31).normalized()
	_wood.ash = 0.25
	for board: int in 4:
		_wood.tint = PAINT * _wood.rng.randf_range(0.85, 1.05)
		var at: Vector3 = hinge + up * ((board + 0.5) * 0.18)
		_wood.board(at + Vector3.LEFT * 0.64, at + Vector3.RIGHT * 0.64, 0.175, 0.024, up)
	for x: float in [-0.45, 0.45]:
		_wood.tint = RAW * 0.8
		_wood.board(hinge + Vector3(x, 0.0, -0.022) + up * 0.03, hinge + Vector3(x, 0.0, -0.022) + up * 0.68, 0.08, 0.022, Vector3.RIGHT)
		_cloth.ash = 0.0
		_cloth.tint = WEB
		_cloth.board(hinge + Vector3(x * 1.3, 0.0, -0.02) + up * 0.42, Vector3(x * 1.3, 0.58, -0.02), 0.035, 0.004, Vector3.RIGHT)


func _fill() -> void:
	var floor_y: float = 0.3
	_iron.ash = 0.06
	_iron.gloss = 0.3
	for index: int in 6:
		# Flat steel boxes of cartridges, one of them taken out and opened.
		var at: Vector3 = Vector3(-0.5 + (index % 3) * 0.165, floor_y + 0.1, -0.17 + (index / 3) * 0.33)
		_iron.tint = Color(0.23, 0.25, 0.18) * _iron.rng.randf_range(0.85, 1.1)
		_iron.box(at, Vector3(0.145, 0.2, 0.29), Basis(Vector3.UP, _iron.rng.randf_range(-0.03, 0.03)))
		_iron.tint = IRON
		_iron.box(at + Vector3(0.0, 0.106, 0.0), Vector3(0.024, 0.012, 0.13))
	_iron.gloss = 0.5
	_iron.tint = Color(0.52, 0.37, 0.16)
	for index: int in 9:
		var at: Vector3 = Vector3(-0.03 + (index % 3) * 0.02, floor_y + 0.14, -0.2 + (index / 3) * 0.03)
		_iron.turned(at, [Vector2(0.001, 0.07), Vector2(0.004, 0.06), Vector2(0.006, 0.045), Vector2(0.006, 0.0)], 6)
	_wood.ash = 0.0
	_wood.tint = RAW * 0.7
	_wood.board(Vector3(0.06, 0.42, -0.35), Vector3(0.06, 0.42, 0.35), 0.24, 0.018, Vector3.UP)
	_cloth.ash = 0.08
	for index: int in 11:
		# Dressings, rolled, each in its paper band.
		var at: Vector3 = Vector3(0.17 + (index % 4) * 0.115, floor_y + 0.14 + (0.07 if index > 7 else 0.0), -0.2 + (index / 4) * 0.2)
		_cloth.frame = Transform3D(Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, _cloth.rng.randf_range(-0.25, 0.25)), at)
		_cloth.tint = LINEN * _cloth.rng.randf_range(0.88, 1.04)
		_cloth.turned(Vector3(0.0, -0.075, 0.0), [Vector2(0.002, 0.15), Vector2(0.046, 0.15), Vector2(0.05, 0.14), Vector2(0.05, 0.01), Vector2(0.046, 0.0), Vector2(0.002, 0.0)], 9)
		_cloth.tint = Color(0.3, 0.38, 0.3)
		_cloth.turned(Vector3(0.0, -0.025, 0.0), [Vector2(0.0515, 0.05), Vector2(0.0515, 0.0)], 9)
	_cloth.frame = Transform3D.IDENTITY


## Slack silk in long folds from its crown, thin enough to follow the stones.
func _drop_parachute() -> void:
	_cloth.ash = 0.3
	var rows: Array[PackedVector3Array] = []
	var tints: PackedColorArray = PackedColorArray()
	var rings: int = 11
	var sides: int = 48
	for ring: int in rings + 1:
		var out: float = float(ring) / rings
		var row: PackedVector3Array = PackedVector3Array()
		for side: int in sides + 1:
			var angle: float = -TAU * side / sides
			var gore: float = sin(angle * 12.0 + out * 2.0)
			var uneven: float = 1.0 + 0.16 * sin(angle * 2.0 + 0.6) + 0.1 * sin(angle * 5.0 + 2.0) + 0.05 * gore
			var at: Vector2 = Vector2(cos(angle) * SPREAD.x, sin(angle) * SPREAD.y) * out * uneven
			var high: float = 0.05 + 0.24 * exp(-pow((out - 0.35 - 0.12 * sin(angle * 3.0)) / 0.2, 2.0)) * (0.6 + 0.4 * sin(angle * 2.0 + 1.0))
			high += 0.045 * gore * smoothstep(0.1, 0.5, out) + 0.02 * sin(angle * 23.0 + out * 9.0) * out
			high = maxf(high, 0.012) * (1.0 - smoothstep(0.86, 1.0, out)) - 0.05 * smoothstep(0.93, 1.0, out)
			row.append(SPREAD_AT + Vector3(at.x, high + (SPREAD_AT.x + at.x) * ground_slope.x + (SPREAD_AT.z + at.y) * ground_slope.y, at.y))
			# Every sixth gore was dyed, to be found by.
			var dyed: bool = posmod(side / 4, 6) == 0
			tints.append((Color(0.5, 0.22, 0.1) if dyed else SILK) * (0.93 + 0.07 * gore))
		rows.append(row)
	_cloth.skin(rows, false, tints)
	_cloth.tint = SILK * 0.8
	_cloth.ash = 0.0
	for index: int in 10:
		var angle: float = lerpf(-2.7, -0.4, index / 9.0)
		var rim: Vector3 = SPREAD_AT + Vector3(cos(angle) * SPREAD.x, 0.0, sin(angle) * SPREAD.y) * 0.97
		var tied: Vector3 = Vector3(-0.6 if index < 5 else 0.6, 0.5, 0.4)
		var slack: Vector3 = rim.lerp(Vector3(tied.x, 0.0, tied.z + 0.12), 0.55) + Vector3(0.12 * sin(index * 2.3), 0.0, 0.0)
		var way: Array[Vector3] = [rim, slack, Vector3(tied.x * 0.98, 0.0, tied.z + 0.1), tied]
		for bend: int in 3:
			way[bend].y = 0.02 + way[bend].x * ground_slope.x + way[bend].z * ground_slope.y
		for bend: int in 3:
			_cloth.board(way[bend], way[bend + 1], 0.006, 0.006, Vector3(1.0, 0.3, 0.2), Vector2.ZERO, [2, 3])
