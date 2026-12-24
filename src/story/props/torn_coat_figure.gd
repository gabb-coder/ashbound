class_name TornCoatFigure
extends Node3D
## The coat in the yard as it lies: on its back, open, one sleeve flung up and
## the other drawn out the way somebody went, its shoulder torn off in strips
## and threads after it. Collar at -X, hem at +X. Nobody is in it.

const WOOL: Color = Color(0.34, 0.295, 0.215)
const LINING: Color = Color(0.24, 0.1, 0.075)
const THREAD: Color = Color(0.55, 0.47, 0.34)
const HORN: Color = Color(0.13, 0.1, 0.07)
## From collar to hem, and half its width at the shoulders and at the hem, m.
const LONG: float = 1.24
const HALF: Vector2 = Vector2(0.29, 0.39)
const COLLAR_X: float = -0.5
## Where the shoulder is torn, and which way it was pulled.
const TEAR: Vector3 = Vector3(-0.36, 0.05, 0.21)
const PULL: Vector3 = Vector3(0.62, 0.0, 0.78)

@export var cloth: Material
## Not drawn further than this, m.
@export var seen_to: float = 90.0

var _coat: FarmMesh = FarmMesh.new(81)


func _ready() -> void:
	_coat.ash = 0.2
	_lay_body()
	_lay_sleeve([Vector3(-0.4, 0.04, -0.2), Vector3(-0.52, 0.045, -0.31), Vector3(-0.7, 0.04, -0.33), Vector3(-0.86, 0.03, -0.27)])
	_lay_sleeve([TEAR + Vector3(0.06, 0.0, 0.11), Vector3(-0.22, 0.055, 0.44), Vector3(-0.02, 0.05, 0.58), Vector3(0.16, 0.035, 0.76)])
	_raise_collar()
	_tear_shoulder()
	_sew_buttons()
	_coat.place(self, "Cloth", cloth).visibility_range_end = seen_to


## How high the cloth lies at `x` along it and `side`, -1 to 1 across it, m.
func _height(x: float, side: float) -> float:
	var ridge: float = sin(side * 9.0 + x * 5.0 + 1.4 * sin(x * 4.1))
	var cross: float = sin(x * 17.0 - side * 4.0) * (0.4 + 0.6 * absf(side))
	var creases: float = 0.017 * ridge + 0.008 * cross + 0.006 * sin(side * 31.0 + x * 13.0)
	return maxf((0.062 + creases) * (1.0 - pow(absf(side), 5.0)), 0.0)


func _half_at(x: float) -> float:
	var along: float = (x - COLLAR_X) / LONG
	var neck: float = smoothstep(-0.02, 0.13, along)
	return lerpf(0.09, lerpf(HALF.x, HALF.y, along), neck) + 0.012 * sin(x * 21.0)


func _lay_body() -> void:
	var rows: Array[PackedVector3Array] = []
	var tints: PackedColorArray = PackedColorArray()
	for step: int in 19:
		var x: float = COLLAR_X + LONG * step / 18.0
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in 19:
			var side: float = 1.0 - column / 9.0
			var z: float = side * _half_at(x)
			# The hem is not straight on the ground.
			var slip: float = 0.03 * sin(side * 5.0) * smoothstep(0.6, 1.0, step / 18.0)
			var at: Vector3 = Vector3(x + slip, _height(x, side), z)
			# It lies open: between its fronts one sees the lining, lower down.
			var gap: float = 0.03 + 0.12 * smoothstep(0.1, 1.0, step / 18.0)
			var opened: float = 1.0 - smoothstep(gap * 0.6, gap * 1.25, absf(side + 0.12))
			at.y = lerpf(at.y, 0.014, opened)
			var torn: float = 1.0 - smoothstep(0.05, 0.13, Vector2(x - TEAR.x, z - TEAR.z).length())
			at.y = lerpf(at.y, 0.012, torn)
			tints.append(WOOL.lerp(LINING, maxf(opened, torn)) * _coat.rng.randf_range(0.9, 1.05))
			row.append(at)
		rows.append(row)
	_coat.skin(rows, false, tints)


## Empty: flat, but for its folds. `spine` from the shoulder to the cuff.
func _lay_sleeve(spine: PackedVector3Array) -> void:
	var rows: Array[PackedVector3Array] = []
	var tints: PackedColorArray = PackedColorArray()
	var curve: Curve3D = Curve3D.new()
	for index: int in spine.size():
		var lean: Vector3 = (spine[mini(index + 1, spine.size() - 1)] - spine[maxi(index - 1, 0)]) * 0.17
		curve.add_point(spine[index], -lean, lean)
	var length: float = curve.get_baked_length()
	for step: int in 10:
		var along: float = step / 9.0
		var at: Vector3 = curve.sample_baked(along * length)
		var way: Vector3 = curve.sample_baked(minf(along * length + 0.02, length)) - curve.sample_baked(maxf(along * length - 0.02, 0.0))
		var side: Vector3 = Vector3(way.x, 0.0, way.z).normalized().cross(Vector3.UP)
		var wide: float = lerpf(0.105, 0.07, along)
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in 9:
			var across: float = 1.0 - column / 4.0
			var fold: float = 0.7 + 0.3 * sin(along * 24.0 + across * 3.0)
			row.append(Vector3(at.x, 0.0, at.z) + side * across * wide + Vector3.UP * (0.004 + at.y * fold * (1.0 - pow(absf(across), 4.0))))
			tints.append(WOOL * (0.62 if step == 8 else 0.97))
		rows.append(row)
	_coat.skin(rows, true, tints)


func _raise_collar() -> void:
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
		for step: int in 7:
			var along: float = step / 6.0
			var foot: Vector3 = Vector3(COLLAR_X + 0.02 + along * along * 0.24, 0.045, side * (0.02 + 0.115 * sin(along * PI * 0.62)))
			rows[0].append(foot + Vector3(-0.035, 0.05 - 0.03 * along, side * 0.03))
			rows[1].append(foot + Vector3(-0.012, 0.045 - 0.022 * along, side * 0.05))
			rows[2].append(foot + Vector3(0.02, 0.012, side * (0.085 + 0.02 * along)))
		_coat.tint = WOOL * 0.72
		_coat.skin(rows, true)


## Strips of it still hang on, drawn the way the pull went; threads lie on.
func _tear_shoulder() -> void:
	var rng: RandomNumberGenerator = _coat.rng
	for index: int in 9:
		var turn: float = rng.randf_range(-0.75, 0.75)
		var way: Vector3 = PULL.rotated(Vector3.UP, turn)
		var side: Vector3 = way.cross(Vector3.UP)
		var from: Vector3 = TEAR + side * rng.randf_range(-0.09, 0.09) + way * 0.03
		var long: float = rng.randf_range(0.1, 0.3)
		var wide: float = rng.randf_range(0.012, 0.028)
		var rows: Array[PackedVector3Array] = []
		for step: int in 5:
			var along: float = step / 4.0
			var at: Vector3 = from + way * long * along + side * 0.02 * sin(along * 5.0 + index)
			at.y = lerpf(0.06, 0.006, smoothstep(0.0, 0.8, along)) + 0.012 * absf(sin(along * 7.0 + index))
			var half: float = wide * (1.0 - 0.85 * along)
			rows.append(PackedVector3Array([at - side * half, at + side * half]))
		_coat.tint = (WOOL if index % 3 != 0 else LINING) * rng.randf_range(0.8, 1.15)
		_coat.skin(rows, true)
	_coat.tint = THREAD
	for index: int in 13:
		var at: Vector3 = TEAR + PULL * rng.randf_range(0.05, 1.1) + PULL.cross(Vector3.UP) * rng.randf_range(-0.2, 0.2)
		at.y = 0.006
		var turn: float = rng.randf_range(-1.1, 1.1)
		for bit: int in 3:
			var next: Vector3 = at + PULL.rotated(Vector3.UP, turn) * rng.randf_range(0.03, 0.08)
			_coat.board(at, next, 0.0028, 0.002, PULL.cross(Vector3.UP), Vector2.ZERO, [1, 2, 3])
			at = next
			turn += rng.randf_range(-0.8, 0.8)


## Four are left of five.
func _sew_buttons() -> void:
	_coat.gloss = 0.6
	_coat.ash = 0.0
	_coat.tint = HORN
	for index: int in 5:
		if index == 1:
			continue
		var x: float = -0.24 + index * 0.17
		var side: float = -0.32 - 0.05 * index / 5.0
		_coat.turned(Vector3(x, _height(x, side), side * _half_at(x)), [
			Vector2(0.001, 0.007), Vector2(0.011, 0.008), Vector2(0.015, 0.005), Vector2(0.015, 0.0),
		], 7)
	_coat.gloss = 0.0
