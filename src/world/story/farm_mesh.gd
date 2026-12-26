class_name FarmMesh
extends RefCounted
## Builds what Cold Acre is made of (farm_surface.gdshader) out of boards,
## stones, sheets and cloth, each with what the place has seen: a tint, how
## burnt it is at either end, how much ash can lie on it. Everything built
## with one FarmMesh is one mesh and one draw. The same every time: what looks
## like chance comes from a seed.

## The photographed boards are this wide, and so many side by side in one
## photo of this size, m.
const PLANK: float = 0.3
const PLANKS: int = 5
## The faces of a box by its corners (bit 0 x, bit 1 y, bit 2 z), each as
## seen from outside: top left, top right, bottom right, bottom left.
const FACES: Array[Array] = [
	[7, 3, 1, 5], [2, 6, 4, 0], [2, 3, 7, 6], [4, 5, 1, 0], [6, 7, 5, 4], [3, 2, 0, 1],
]

## Over how much of its last distance a small thing fades out, m.
const FADE: float = 4.0

## What is built next.
var tint: Color = Color.WHITE
var burn: float = 0.0
var ash: float = 1.0
var gloss: float = 0.0
## Where it is built: everything given is in this frame.
var frame: Transform3D = Transform3D.IDENTITY
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _vertices: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _tangents: PackedFloat32Array = []
var _colors: PackedColorArray = []
var _uvs: PackedVector2Array = []
var _uv2s: PackedVector2Array = []
var _indices: PackedInt32Array = []


func _init(from_seed: int = 1) -> void:
	rng.seed = from_seed


## A flat piece with the corners `a` (top left), `b`, `c`, `d` as seen from
## its front, mapped in metres from `uv`. `burns` at each corner. `level`: the
## way its courses run, if not along its top edge.
func quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector2 = Vector2.ZERO,
	burns: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0), level: Vector3 = Vector3.ZERO
) -> void:
	var right: Vector3 = b - a if b != a else c - d
	var down: Vector3 = d - a if d != a else c - b
	var normal: Vector3 = down.cross(right).normalized()
	if normal == Vector3.ZERO:
		return
	var tangent: Vector3 = right.normalized() if level == Vector3.ZERO else level
	var fall: Vector3 = tangent.cross(normal)
	var first: int = _vertices.size()
	var corners: Array[Vector3] = [a, b, c, d]
	for index: int in 4:
		var from: Vector3 = corners[index] - a
		_add(
			corners[index], normal, tangent, uv + Vector2(from.dot(tangent), from.dot(fall)),
			burn if burns[index] < 0.0 else burns[index],
		)
	_indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


## A box with its eight corners given (bit 0 x, bit 1 y, bit 2 z). `burns`:
## at its lower and at its upper end. `skip`: faces nobody sees.
func block(corners: PackedVector3Array, burns: Vector2, uv: Vector2, skip: Array[int] = []) -> void:
	for face: int in FACES.size():
		if skip.has(face):
			continue
		var at: Array = FACES[face]
		var singe: Vector4 = Vector4.ZERO
		for index: int in 4:
			singe[index] = burns.y if at[index] & 2 else burns.x
		quad(corners[at[0]], corners[at[1]], corners[at[2]], corners[at[3]], uv, singe)


## A box round `centre`; the grain runs along its own Y.
func box(centre: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY, loose: float = 0.0, skip: Array[int] = []) -> void:
	var corners: PackedVector3Array = PackedVector3Array()
	for index: int in 8:
		var corner: Vector3 = Vector3(
			size.x if index & 1 else -size.x, size.y if index & 2 else -size.y,
			size.z if index & 4 else -size.z,
		) * 0.5
		corners.append(centre + turn * corner + _shift(loose))
	block(corners, Vector2(burn, burn), _anywhere(), skip)


## A board or a beam from `from` to `to`, `width` across `side` and `depth`
## the other way, its grain along it. `burns` at either end; a burnt end is
## eaten away to a point.
func board(
	from: Vector3, to: Vector3, width: float, depth: float, side: Vector3,
	burns: Vector2 = Vector2.ZERO, skip: Array[int] = []
) -> void:
	var up: Vector3 = (to - from).normalized()
	var across: Vector3 = (side - up * side.dot(up)).normalized()
	var out: Vector3 = across.cross(up)
	var corners: PackedVector3Array = PackedVector3Array()
	for index: int in 8:
		var singe: float = burns.y if index & 2 else burns.x
		var left: float = 1.0 - smoothstep(0.6, 1.0, singe) * rng.randf_range(0.45, 0.8)
		var corner: Vector3 = across * width * (0.5 if index & 1 else -0.5) * left
		corner += out * depth * (0.5 if index & 4 else -0.5) * left
		var end: Vector3 = to if index & 2 else from
		corners.append(end + corner - up * (rng.randf() * 0.12 * (1.0 - left) * (1.0 if index & 2 else -1.0)))
	# One board of the photo each, whichever.
	var uv: Vector2 = Vector2(
		(rng.randi() % PLANKS + 0.5) * PLANK - minf(width, PLANK) * 0.5, rng.randf() * 3.0
	)
	block(corners, burns, uv, skip)


## A rough stone; what it lies on hides its lower side.
func stone(centre: Vector3, size: Vector3, turn: float = 0.0, loose: float = 0.18) -> void:
	box(centre, size, Basis(Vector3.UP, turn), minf(size.x, minf(size.y, size.z)) * loose, [3])


## A smooth skin over rows of points, seen from the side its rows and columns
## turn clockwise to (columns to the right, rows down), and from behind too if
## `both_sides`. `tints` for each point, or none.
func skin(
	rows: Array[PackedVector3Array], both_sides: bool = false, tints: PackedColorArray = [],
	uv: Vector2 = Vector2.ZERO
) -> void:
	for side: int in (2 if both_sides else 1):
		var first: int = _vertices.size()
		var turn: float = 1.0 if side == 0 else -1.0
		var down: float = 0.0
		for row: int in rows.size():
			var points: PackedVector3Array = rows[row]
			var last: int = points.size() - 1
			var along: float = 0.0
			if row > 0:
				down += points[last / 2].distance_to(rows[row - 1][last / 2])
			for column: int in points.size():
				var right: Vector3 = points[mini(column + 1, last)] - points[maxi(column - 1, 0)]
				var below: Vector3 = (
					rows[mini(row + 1, rows.size() - 1)][column] - rows[maxi(row - 1, 0)][column]
				)
				if column > 0:
					along += points[column].distance_to(points[column - 1])
				var normal: Vector3 = below.cross(right).normalized() * turn
				if normal == Vector3.ZERO:
					normal = Vector3.UP * turn
				var kept: Color = tint
				if not tints.is_empty():
					tint = tints[row * points.size() + column]
				_add(
					points[column], normal, right.normalized() if right != Vector3.ZERO else Vector3.RIGHT,
					uv + Vector2(along, down), burn,
				)
				tint = kept
		var across: int = rows[0].size()
		for row: int in rows.size() - 1:
			for column: int in across - 1:
				var a: int = first + row * across + column
				var d: int = a + across
				if side == 0:
					_indices.append_array([a, a + 1, d + 1, a, d + 1, d])
				else:
					_indices.append_array([a, d + 1, a + 1, a, d, d + 1])


## Something turned on a lathe: `profile` from top to bottom, x its radius and
## y its height over `foot`, seen from outside.
func turned(foot: Vector3, profile: PackedVector2Array, sides: int, both_sides: bool = false) -> void:
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in profile:
		var row: PackedVector3Array = PackedVector3Array()
		for side: int in sides + 1:
			var angle: float = TAU * side / sides
			row.append(foot + Vector3(sin(angle) * ring.x, ring.y, cos(angle) * ring.x))
		rows.append(row)
	skin(rows, both_sides)


## Gives each corner built so far its own share of ash.
func set_ash(shares: PackedFloat32Array) -> void:
	for index: int in mini(shares.size(), _uv2s.size()):
		_uv2s[index].x = shares[index]


func triangle_count() -> int:
	return _indices.size() / 3


## All that was built as the arrays of one surface, for whoever joins them with
## others first; empty if nothing was.
func arrays() -> Array:
	var surface: Array = []
	if _indices.is_empty():
		return surface
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = _vertices
	surface[Mesh.ARRAY_NORMAL] = _normals
	surface[Mesh.ARRAY_TANGENT] = _tangents
	surface[Mesh.ARRAY_COLOR] = _colors
	surface[Mesh.ARRAY_TEX_UV] = _uvs
	surface[Mesh.ARRAY_TEX_UV2] = _uv2s
	surface[Mesh.ARRAY_INDEX] = _indices
	return surface


## The mesh, drawn with `material`; null if nothing was built.
func commit(material: Material) -> ArrayMesh:
	if _indices.is_empty():
		return null
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	mesh.surface_set_material(0, material)
	return mesh


## Puts the mesh under `parent` as `title`.
func place(parent: Node3D, title: String, material: Material, layers: int = 1) -> MeshInstance3D:
	var figure: MeshInstance3D = MeshInstance3D.new()
	figure.name = title
	figure.mesh = commit(material)
	figure.layers = layers
	parent.add_child(figure)
	return figure


## Draws `figure` no further than `distance` from its middle to the eye, m, and
## has it fade over the last FADE of it: forward_plus thins it out, the browser
## keeps it that much longer once it is there.
static func end_at(figure: GeometryInstance3D, distance: float) -> void:
	figure.visibility_range_end = distance
	figure.visibility_range_end_margin = FADE
	figure.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _add(point: Vector3, normal: Vector3, tangent: Vector3, uv: Vector2, singe: float) -> void:
	_vertices.append(frame * point)
	_normals.append(frame.basis * normal)
	var along: Vector3 = frame.basis * tangent
	_tangents.append_array([along.x, along.y, along.z, 1.0])
	_colors.append(Color(tint.r, tint.g, tint.b, clampf(singe, 0.0, 1.0)))
	_uvs.append(uv)
	_uv2s.append(Vector2(ash, gloss))


func _shift(most: float) -> Vector3:
	if most <= 0.0:
		return Vector3.ZERO
	return Vector3(
		rng.randf_range(-most, most), rng.randf_range(-most, most), rng.randf_range(-most, most)
	)


func _anywhere() -> Vector2:
	return Vector2(rng.randf(), rng.randf()) * 5.0
