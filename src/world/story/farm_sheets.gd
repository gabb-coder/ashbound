class_name FarmSheets
extends RefCounted
## Corrugated sheets nailed over a frame, as on the barn and the water house
## at Cold Acre: each a little out of line with the next, of its own age, and
## here and there with a corner the wind has bent up.

## A sheet covers this much, across its waves and along them, m.
const SHEET: Vector2 = Vector2(0.84, 2.3)
const LAP: float = 0.07

var _tin: FarmMesh


func _init(tin: FarmMesh) -> void:
	_tin = tin


## Covers a wall or a slope: `a` its top left corner as seen from outside,
## `right` and `down` its edges, m. `skips`: Vector2i(column, row) of sheets
## that are not there. `foot`: how rusty its lowest row is, 0 to 1.
func cover(a: Vector3, right: Vector3, down: Vector3, skips: Array[Vector2i] = [], foot: float = 0.0) -> void:
	var out: Vector3 = down.cross(right).normalized()
	var columns: int = maxi(roundi(right.length() / SHEET.x), 1)
	var rows: int = maxi(ceili(down.length() / SHEET.y), 1)
	var across: Vector3 = right / columns
	var along: Vector3 = down / rows
	for row: int in rows:
		for column: int in columns:
			if skips.has(Vector2i(column, row)):
				continue
			# Upper sheets lie over lower ones.
			var lift: float = 0.006 + 0.007 * (column % 2) + 0.012 * (rows - 1 - row)
			var corner: Vector3 = a + across * column + along * row + out * lift
			var lap: Vector3 = down.normalized() * (LAP if row < rows - 1 else 0.0)
			_age(foot if row == rows - 1 else 0.0)
			sheet(corner, across + right.normalized() * LAP * 0.5, along + lap, out)


## A wall all round, sheet by sheet; the four corners go sunwise.
func walls(room: AABB, skips: Array[Array]) -> void:
	var low: Vector3 = Vector3(room.position.x, 0.02, room.position.z)
	var high: Vector3 = room.end
	var down: Vector3 = Vector3.DOWN * (high.y - low.y)
	var corners: Array[Vector3] = [
		Vector3(high.x, high.y, low.z), Vector3(low.x, high.y, low.z), Vector3(low.x, high.y, high.z), high,
	]
	for side: int in 4:
		var gaps: Array[Vector2i] = []
		gaps.assign(skips[side])
		cover(corners[side], corners[(side + 1) % 4] - corners[side], down, gaps, 0.9)


## Nobody gets in, and no light gets through: what a gap shows is this.
static func darken(wood: FarmMesh, room: AABB, peak: float) -> void:
	wood.burn = 1.0
	wood.ash = 0.0
	var inside: AABB = room.grow(-0.07)
	wood.box(inside.get_center(), inside.size)
	if peak > room.end.y + 0.1:
		for x: float in [inside.position.x, inside.end.x]:
			var top: Vector3 = Vector3(x, peak, room.get_center().z)
			var north: Vector3 = Vector3(x, inside.end.y, inside.position.z)
			var south: Vector3 = Vector3(x, inside.end.y, inside.end.z)
			if x == inside.position.x:
				wood.quad(top, top, south, north)
			else:
				wood.quad(top, top, north, south)
		var west: Vector3 = Vector3(inside.position.x, peak, room.get_center().z)
		var along: Vector3 = Vector3.RIGHT * inside.size.x
		var fall: Vector3 = Vector3(0.0, inside.end.y - peak, inside.size.z * 0.5)
		wood.quad(west, west + along, west + along + fall, west + fall)
		fall.z = -fall.z
		wood.quad(west + along, west, west + fall, west + along + fall)
	wood.burn = 0.0
	wood.ash = 0.3


## The outline of a gable over a wall: `peak` between `left` and `right`,
## as seen from outside, cut from upright sheets.
func gable(left: Vector3, peak: Vector3, right: Vector3) -> void:
	var out: Vector3 = Vector3.DOWN.cross(right - left).normalized()
	var width: float = left.distance_to(right)
	var columns: int = maxi(roundi(width / SHEET.x), 2)
	columns += columns % 2
	var rise: float = peak.y - left.y
	for column: int in columns:
		var from: float = float(column) / columns
		var to: float = float(column + 1) / columns
		var low_left: Vector3 = left.lerp(right, from) + out * (0.02 + 0.007 * (column % 2))
		var low_right: Vector3 = left.lerp(right, to) + out * (0.02 + 0.007 * (column % 2))
		var up_left: Vector3 = low_left + Vector3.UP * rise * (1.0 - absf(from * 2.0 - 1.0))
		var up_right: Vector3 = low_right + Vector3.UP * rise * (1.0 - absf(to * 2.0 - 1.0))
		_age(0.0)
		_tin.quad(up_left, up_right, low_right, low_left, _somewhere(), Vector4(-1, -1, -1, -1), (right - left).normalized())


## One sheet: flat but for a corner that has come away, seen from both sides
## where it has.
func sheet(a: Vector3, right: Vector3, down: Vector3, out: Vector3) -> void:
	var rng: RandomNumberGenerator = _tin.rng
	var bend: float = rng.randf_range(0.05, 0.16) if rng.randf() < 0.07 else 0.0
	var uv: Vector2 = _somewhere()
	var b: Vector3 = a + right
	var c: Vector3 = b + down
	var d: Vector3 = a + down
	if bend == 0.0:
		_tin.quad(a, b, c, d, uv)
		return
	# The lower right quarter curls up.
	var side: Vector3 = b + down * 0.6
	var foot: Vector3 = d + right * 0.45
	var tip: Vector3 = c + out * bend - down * 0.03
	_tin.quad(a, b, side, a + down * 0.6, uv)
	_tin.quad(a + down * 0.6, side, foot, d, uv + Vector2(0.0, down.length() * 0.6))
	_tin.quad(side, tip, tip, foot, uv + Vector2(0.4, down.length() * 0.6))
	_tin.quad(tip, side, foot, tip, uv)


func _age(foot: float) -> void:
	var rng: RandomNumberGenerator = _tin.rng
	var grey: float = rng.randf_range(0.6, 0.98)
	_tin.tint = Color(grey, grey * rng.randf_range(0.93, 1.0), grey * rng.randf_range(0.86, 1.0))
	_tin.burn = 0.0
	if rng.randf() < 0.16:
		# One gone to rust all over.
		_tin.tint = Color(0.42, 0.27, 0.2) * rng.randf_range(0.8, 1.2)
	elif foot > 0.0:
		_tin.tint = _tin.tint.lerp(Color(0.45, 0.32, 0.25), foot * rng.randf())


## Waves of neighbours line up; the photo under them does not.
func _somewhere() -> Vector2:
	return Vector2(_tin.rng.randi_range(0, 60) * 0.076, _tin.rng.randf() * 4.0)


## The sheet that hangs loose from `hinge` (its -Z edge; it lies along +Z),
## with real waves in it: it is seen against the sky, from both sides.
static func hang(hinge: Node3D, from_x: float, size: Vector2, material: ShaderMaterial) -> MeshInstance3D:
	var tin: FarmMesh = FarmMesh.new(44)
	tin.tint = Color(0.62, 0.5, 0.42)
	tin.ash = 0.25
	var wave: float = material.get_shader_parameter(&"wave_m")
	var deep: float = material.get_shader_parameter(&"wave_depth_m") * 0.5
	var columns: int = roundi(size.x / wave) * 3
	var rows: Array[PackedVector3Array] = []
	for down: int in 4:
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in columns + 1:
			var x: float = float(column) / columns * size.x
			var share: float = down / 3.0
			# Its lower corner was bent long ago.
			var bent: float = 0.07 * share * share * smoothstep(0.5, 1.0, x / size.x)
			row.append(Vector3(from_x + x, 0.03 + bent + deep * sin(TAU * x / wave), share * size.y))
		rows.append(row)
	tin.skin(rows, true)
	var smooth: ShaderMaterial = material.duplicate()
	smooth.set_shader_parameter(&"wave_m", 0.0)
	smooth.set_shader_parameter(&"splash_m", 0.0)
	return tin.place(hinge, "Tin", smooth)
