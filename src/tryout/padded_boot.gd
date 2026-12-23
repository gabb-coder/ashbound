class_name PaddedBoot
extends Node3D
## One winter boot of whoever is hauled: a leather foot and shaft in one
## shape, on a rubber sole. The ankle is at its origin; the toes point along
## -Z and the leg goes up along +Y.

## Down the foot from the heel to the toes: how far along, half its width
## there, and its top, m.
const FOOT: Array[Vector3] = [
	Vector3(0.09, 0.026, -0.03), Vector3(0.072, 0.045, 0.0), Vector3(0.028, 0.054, 0.03),
	Vector3(-0.035, 0.053, 0.03), Vector3(-0.085, 0.052, 0.002), Vector3(-0.13, 0.057, -0.018),
	Vector3(-0.17, 0.056, -0.028), Vector3(-0.205, 0.046, -0.038), Vector3(-0.225, 0.025, -0.055),
]
const UNDERSIDE: float = -0.086
const SOLE_THICK: float = 0.02
## The sole stands out from the leather this far, m.
const WELT: float = 0.005
## Up the shaft from inside the foot: how high, its radius across and its
## radius front to back, m.
const SHAFT: Array[Vector3] = [
	Vector3(-0.04, 0.052, 0.06), Vector3(0.0, 0.064, 0.074), Vector3(0.05, 0.084, 0.09),
	Vector3(0.11, 0.09, 0.093), Vector3(0.18, 0.095, 0.097), Vector3(0.188, 0.088, 0.09),
]
const SHAFT_BACK: float = 0.008
const AROUND: int = 24
## Above 1 the foot is boxier than an ellipse.
const SQUARENESS: float = 1.35


func _init(leather: Material, rubber: Material) -> void:
	var foot: Array[PackedVector3Array] = []
	var sole: Array[PackedVector3Array] = []
	for cut: Vector3 in FOOT:
		foot.append(_upright_ring(cut.x, cut.y, UNDERSIDE, cut.z))
		var welt: float = cut.x * (1.0 + WELT / 0.2)
		sole.append(_upright_ring(welt, cut.y + WELT, UNDERSIDE - SOLE_THICK, UNDERSIDE + 0.004))
	var shaft: Array[PackedVector3Array] = []
	for cut: Vector3 in SHAFT:
		var ring: PackedVector3Array = []
		for step: int in AROUND:
			var angle: float = -TAU * step / AROUND
			ring.append(Vector3(cos(angle) * cut.y, cut.x, sin(angle) * cut.z + SHAFT_BACK))
		shaft.append(ring)
	_add(_skin([foot, shaft]), leather)
	_add(_skin([sole]), rubber)


func _add(shape: Mesh, look: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = shape
	part.material_override = look
	add_child(part)


## A cut across the foot `along` it, from `bottom` to `top`.
func _upright_ring(along: float, half_width: float, bottom: float, top: float) -> PackedVector3Array:
	var ring: PackedVector3Array = []
	for step: int in AROUND:
		var angle: float = TAU * step / AROUND
		var across: float = signf(cos(angle)) * pow(absf(cos(angle)), 1.0 / SQUARENESS)
		var up: float = signf(sin(angle)) * pow(absf(sin(angle)), 1.0 / SQUARENESS)
		ring.append(Vector3(
			across * half_width, lerpf(bottom, top, up * 0.5 + 0.5), along
		))
	return ring


## A smooth skin over each row of rings, closed at both ends.
func _skin(rows: Array) -> Mesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first: int = 0
	for row: Array[PackedVector3Array] in rows:
		var ends: Array[Vector3] = [_middle(row[0]), _middle(row[-1])]
		for index: int in row.size():
			for step: int in AROUND:
				tool.set_uv(Vector2(float(step) / AROUND, index * 0.12))
				tool.add_vertex(row[index][step])
		for end: Vector3 in ends:
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(end)
		var last: int = first + (row.size() - 1) * AROUND
		var tip: int = first + row.size() * AROUND
		for step: int in AROUND:
			var next: int = (step + 1) % AROUND
			for index: int in row.size() - 1:
				var here: int = first + index * AROUND
				for corner: int in [
					here + step, here + next, here + AROUND + step,
					here + next, here + AROUND + next, here + AROUND + step,
				]:
					tool.add_index(corner)
			for corner: int in [
				tip, first + next, first + step, tip + 1, last + step, last + next
			]:
				tool.add_index(corner)
		first = tip + 2
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()


func _middle(ring: PackedVector3Array) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for point: Vector3 in ring:
		sum += point
	return sum / ring.size()
