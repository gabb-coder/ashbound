class_name KitMesh
extends RefCounted
## Writes one surface for the kit, by the vertex contract of
## scenery_surface.gdshader (as FarmMesh does): boxes, stones, tubes and skins.
## Boxes are copied from shapes made once and moved as whole arrays, since a
## place is built of a thousand of them while somebody is walking up to it.

## How a box is worn: sawn sharp, its edges rubbed, or never more than hewn.
enum Cut { SHARP, WORN, HEWN }

const CORNERS: int = KitShapes.CORNERS
## A heap has so many sides, and turns inward this far over its middle, as a
## share of its height: a steep one further up.
const HEAP_SIDES: int = 6
const HEAP_WAIST: Vector2 = Vector2(0.3, 0.1)
const TRIANGLES_OF_A_HEAP: int = 28
## Its lower side is left open.
const TRIANGLES_OF_A_BOX: int = 10
## The most pixels in a row that an Image takes.
const ROW: int = 16384

## What is built next: its tint, how burnt it is, how much ash may lie on it
## and how much smoother than the rest it is worn.
var tint: Color = Color.WHITE
var burn: float = 0.0
var ash: float = 1.0
var gloss: float = 0.0
## For what only the looks need. What is solid too comes from KitWork.rng.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _vertices: PackedVector3Array = []
var _normals: PackedVector3Array = []
## The way the photo runs at each corner: its tangent but for the last number,
## which is always 1.
var _ways: PackedVector3Array = []
var _colors: PackedColorArray = []
var _uvs: PackedVector2Array = []
var _uv2s: PackedVector2Array = []
var _indices: PackedInt32Array = []


func _init(from_seed: int) -> void:
	rng.seed = from_seed
	KitShapes.ready()


## A box. `uv` is where on the photo each face begins, in metres; with a
## `window` every face shows just that piece of the photo instead, whatever
## its size. `burns` at its lower and upper end, if not `burn`.
func box(
	centre: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY, cut: Cut = Cut.SHARP,
	is_closed: bool = false, window: Rect2 = Rect2(), burns: Vector2 = Vector2(-1.0, -1.0)
) -> void:
	var shape: int = KitShapes.pick(cut, size, is_closed, rng)
	var first: int = _vertices.size()
	var corners: PackedVector3Array = KitShapes.points[shape]
	var only_turned: Transform3D = Transform3D(turn, Vector3.ZERO)
	_vertices.append_array(Transform3D(turn * Basis.from_scale(size), centre) * corners)
	_normals.append_array(only_turned * KitShapes.facings[shape])
	_ways.append_array(only_turned * KitShapes.along[1 if is_closed else 0])
	_indices.append_array(KitShapes.faces_from(first, corners.size() / CORNERS))
	var at: Vector2 = Vector2(rng.randf(), rng.randf()) * 3.0
	if window.has_area():
		var shown: PackedVector2Array = KitShapes.on_photo(window.position, window.size)
		for face: int in corners.size() / CORNERS:
			_uvs.append_array(shown)
	else:
		var flat: PackedVector2Array = KitShapes.on_photo(at, Vector2(size.x, size.z))
		var side: PackedVector2Array = KitShapes.on_photo(at, Vector2(size.z, size.y))
		var front: PackedVector2Array = KitShapes.on_photo(at, Vector2(size.x, size.y))
		for face: PackedVector2Array in [flat, side, side, front, front]:
			_uvs.append_array(face)
		if is_closed:
			_uvs.append_array(flat)
	_see(corners.size(), burn if burns.x < 0.0 else burns.x)
	if burns.x != burns.y:
		var upper: Color = Color(tint.r, tint.g, tint.b, clampf(burns.y, 0.0, 1.0))
		for index: int in corners.size():
			if corners[index].y > 0.0:
				_colors[first + index] = upper


## Something round that is as large as a box of `size`, its top narrower by
## the share `narrows`: a heap or a rock, far off. Its lower side is open. The
## photo as for box().
func heap(
	centre: Vector3, size: Vector3, turn: Basis, narrows: float, window: Rect2 = Rect2()
) -> void:
	var rings: Array[PackedVector3Array] = []
	for ring: Vector2 in [
		Vector2(-0.5, 1.0),
		Vector2(lerpf(HEAP_WAIST.x, HEAP_WAIST.y, narrows), 1.0 - 0.5 * narrows * narrows),
		Vector2(0.5, 1.0 - narrows)
	]:
		var points: PackedVector3Array = PackedVector3Array()
		for side: int in HEAP_SIDES + 1:
			var out: Vector2 = Vector2.from_angle(TAU * side / HEAP_SIDES) * ring.y * 0.5
			points.append(centre + turn * (Vector3(out.x, ring.x, out.y) * size))
		rings.append(points)
	var first: int = _uvs.size()
	for ring: int in 2:
		for side: int in HEAP_SIDES:
			quad(
				rings[ring + 1][side + 1], rings[ring + 1][side], rings[ring][side],
				rings[ring][side + 1]
			)
	var top: PackedVector3Array = rings[2]
	quad(top[0], top[1], top[2], top[3])
	quad(top[0], top[3], top[4], top[5])
	if window.has_area():
		var shown: PackedVector2Array = KitShapes.on_photo(window.position, window.size)
		for index: int in range(first, _uvs.size()):
			_uvs[index] = shown[index % CORNERS]


## A flat piece, its corners `a` (top left), `b`, `c`, `d` as seen from its
## front, the photo laid on in metres from `uv`. `burns` at each corner.
func quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector2 = Vector2.ZERO,
	burns: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0)
) -> void:
	var right: Vector3 = b - a if not b.is_equal_approx(a) else c - d
	var down: Vector3 = d - a if not d.is_equal_approx(a) else c - b
	var normal: Vector3 = down.cross(right).normalized()
	if normal == Vector3.ZERO:
		return
	right = right.normalized()
	var fall: Vector3 = right.cross(normal)
	var first: int = _vertices.size()
	for corner: Vector3 in [a, b, c, d]:
		var from: Vector3 = corner - a
		_vertices.append(corner)
		_normals.append(normal)
		_ways.append(right)
		_uvs.append(uv + Vector2(from.dot(right), from.dot(fall)))
	_indices.append_array(KitShapes.faces_from(first, 1))
	_see(CORNERS, burn)
	for index: int in CORNERS:
		if burns[index] >= 0.0:
			_colors[first + index].a = clampf(burns[index], 0.0, 1.0)


## A flat card cut out of a picture: its corners as for quad(), `window` the
## part of the picture it shows (shares of it), and the way the light falls on
## it, whichever way it looks itself.
func card(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3, window: Rect2, faces: Vector3 = Vector3.UP
) -> void:
	var first: int = _vertices.size()
	quad(a, b, c, d)
	if _vertices.size() == first:
		return
	var shown: PackedVector2Array = KitShapes.on_photo(window.position, window.size)
	for index: int in CORNERS:
		_normals[first + index] = faces
		_uvs[first + index] = shown[index]


func corner_count() -> int:
	return _vertices.size()


## Darkens or bleaches the corners written since `first`: `share` is asked for
## each of them by where it is, and multiplies its tint.
func shade(first: int, share: Callable) -> void:
	for index: int in range(first, _vertices.size()):
		var much: float = share.call(_vertices[index])
		var was: Color = _colors[index]
		_colors[index] = Color(was.r * much, was.g * much, was.b * much, was.a)


## Turns the light of the corners written since `first`: `way` is asked for
## each of them by where it is. A vault of a few flat pieces is round so.
func face(first: int, way: Callable) -> void:
	for index: int in range(first, _vertices.size()):
		_normals[index] = way.call(_vertices[index])


## Shows the photo so many `times` smaller, across and down, on the corners
## written since `first`: boards that narrow are stalks.
func finer(first: int, times: Vector2) -> void:
	for index: int in range(first, _uvs.size()):
		_uvs[index] *= times


## A smooth skin over rows of points, seen from the side its rows and columns
## turn clockwise to (columns to the right, rows down), and from behind too if
## `both_sides`. `burns`: how burnt each row is, if not `burn`. The photo runs
## as in `like_row` in every row, if that is given: a barrel's staves are as many
## at its ends as round its belly, and do not slant.
func skin(
	rows: Array[PackedVector3Array], both_sides: bool = false, burns: PackedFloat32Array = [],
	uv: Vector2 = Vector2.ZERO, like_row: int = -1
) -> void:
	var across: int = rows[0].size()
	for side: int in (2 if both_sides else 1):
		var first: int = _vertices.size()
		var turn: float = 1.0 if side == 0 else -1.0
		var down: float = 0.0
		for row: int in rows.size():
			var points: PackedVector3Array = rows[row]
			var over: PackedVector3Array = rows[maxi(row - 1, 0)]
			var under: PackedVector3Array = rows[mini(row + 1, rows.size() - 1)]
			var paced: PackedVector3Array = points if like_row < 0 else rows[like_row]
			down += points[across / 2].distance_to(over[across / 2])
			var along: float = 0.0
			for column: int in across:
				var right: Vector3 = points[
					mini(column + 1, across - 1)
				] - points[maxi(column - 1, 0)]
				along += paced[column].distance_to(paced[maxi(column - 1, 0)])
				var normal: Vector3 = (
					under[column] - over[column]
				).cross(right).normalized() * turn
				right = right.normalized() if right != Vector3.ZERO else Vector3.RIGHT
				_vertices.append(points[column])
				_normals.append(normal if normal != Vector3.ZERO else Vector3.UP * turn)
				_ways.append(right)
				_uvs.append(uv + Vector2(along, down))
			_see(across, burn if burns.is_empty() else burns[row])
		for row: int in rows.size() - 1:
			for column: int in across - 1:
				var a: int = first + row * across + column
				var d: int = a + across
				if side == 0:
					_indices.append_array([a, a + 1, d + 1, a, d + 1, d])
				else:
					_indices.append_array([a, d + 1, a + 1, a, d, d + 1])


## Something round along `path`, `radii` thick at each point of it: a pole, a
## limb, a hoop. Its grain runs along it. The ends stay open.
func tube(
	path: PackedVector3Array, radii: PackedFloat32Array, sides: int, burns: PackedFloat32Array = []
) -> void:
	var rows: Array[PackedVector3Array] = []
	var last: int = path.size() - 1
	var out: Vector3 = Vector3.ZERO
	for index: int in path.size():
		var way: Vector3 = (path[mini(index + 1, last)] - path[maxi(index - 1, 0)]).normalized()
		if out == Vector3.ZERO:
			out = way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK)
		out = (out - way * out.dot(way)).normalized()
		var side: Vector3 = out.cross(way)
		var row: PackedVector3Array = PackedVector3Array()
		for corner: int in sides + 1:
			var angle: float = TAU * corner / sides
			row.append(path[index] + (out * cos(angle) + side * sin(angle)) * radii[index])
		rows.append(row)
	skin(rows, false, burns, Vector2(rng.randf(), rng.randf()) * 3.0)


## Lets the light fall on all that was built so far more as on an egg of that
## `measure`: `share` of it (0 to 1). Takes the edge off where skins meet.
func round_off(middle: Vector3, measure: Vector3, share: float) -> void:
	for index: int in _vertices.size():
		var out: Vector3 = (_vertices[index] - middle) / (measure * measure)
		_normals[index] = _normals[index].lerp(out.normalized(), share).normalized()


func triangle_count() -> int:
	return _indices.size() / 3


## All of it as the arrays of one surface, turned by `turn`; empty if nothing
## was built.
func arrays(turn: Basis = Basis.IDENTITY) -> Array:
	var surface: Array = []
	if _indices.is_empty():
		return surface
	surface.resize(Mesh.ARRAY_MAX)
	var turned: Transform3D = Transform3D(turn, Vector3.ZERO)
	surface[Mesh.ARRAY_VERTEX] = turned * _vertices
	surface[Mesh.ARRAY_NORMAL] = turned * _normals
	surface[Mesh.ARRAY_TANGENT] = tangents_of(turned * _ways)
	surface[Mesh.ARRAY_COLOR] = _colors
	surface[Mesh.ARRAY_TEX_UV] = _uvs
	surface[Mesh.ARRAY_TEX_UV2] = _uv2s
	surface[Mesh.ARRAY_INDEX] = _indices
	return surface


## Tangents along `ways`: four numbers each, the last always 1. An Image puts
## that in many times faster than a loop here could.
static func tangents_of(ways: PackedVector3Array) -> PackedFloat32Array:
	var made: PackedFloat32Array = PackedFloat32Array()
	for from: int in range(0, ways.size(), ROW):
		var some: PackedVector3Array = ways.slice(from, from + ROW)
		var image: Image = Image.create_from_data(
			some.size(), 1, false, Image.FORMAT_RGBF, some.to_byte_array()
		)
		image.convert(Image.FORMAT_RGBAF)
		made.append_array(image.get_data().to_float32_array())
	return made


## What the last `count` corners have seen.
func _see(count: int, burnt: float) -> void:
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(count)
	colors.fill(Color(tint.r, tint.g, tint.b, clampf(burnt, 0.0, 1.0)))
	_colors.append_array(colors)
	var seen: PackedVector2Array = PackedVector2Array()
	seen.resize(count)
	seen.fill(Vector2(ash, gloss))
	_uv2s.append_array(seen)
