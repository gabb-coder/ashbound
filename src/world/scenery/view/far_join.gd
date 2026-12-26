class_name FarJoin
extends RefCounted
## Makes the two meshes a place is seen as from afar, a little at a time: the
## boxes all its pieces are out there, and if those are more triangles than it may
## have a few shapes with the same outline (FarOutline). Its full mesh is never
## made for it: nobody may ever come near. From the same shapes comes the
## slighter one it is from very far off.

## So many boxes are looked at in one step, and so many are drawn or become
## shapes, unless whoever has it made wants smaller steps (`boxes_a_step`).
const LOOKS_A_STEP: int = 20
const BOXES_A_STEP: int = 6
## Up to so many times what it may be a place is still a slight one.
const MOST_TIMES: float = 1.5

var boxes_a_step: int = BOXES_A_STEP

var _pieces: Array[SceneryPiece]
var _most_triangles: int
var _coarse_triangles: int
var _next: int = 0
## From how much of the sky on a box is one of them, m2.
var _least: float = FarLook.LEAST_OF_A_FEW
## The boxes of each piece, and how many triangles all of them are.
var _boxes: Array[Array] = []
var _count: int = 0
var _mesh: KitMesh = KitMesh.new(0)
var _coarse: KitMesh = KitMesh.new(0)
var _outline: FarOutline = FarOutline.new()
## What is still to be done, one after the other. Each does a piece of it and
## returns whether that was the last.
var _works: Array[Callable] = []


## `coarse_triangles`: about how many coarse_surface() has.
func _init(
	pieces: Array[SceneryPiece], most_triangles: int, coarse_triangles: int = 0
) -> void:
	_pieces = pieces
	_most_triangles = most_triangles
	_coarse_triangles = coarse_triangles
	if not pieces.is_empty():
		_works.append(_look_at_pieces)


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if not _works.is_empty() and _works[0].call():
		_works.pop_front()
	return _works.is_empty()


## All of it, once the last one is joined; null for nothing.
func mesh() -> ArrayMesh:
	return mesh_of(surface(Basis.IDENTITY))


## The same as arrays, turned by `basis`.
func surface(basis: Basis) -> Array:
	var made: Array = _mesh.arrays(basis)
	return made if not made.is_empty() else empty_surface()


## Its outline, turned by `basis`; `whole`, which surface() has given, if that is
## slight enough.
func coarse_surface(whole: Array, basis: Basis = Basis.IDENTITY) -> Array:
	return whole if _is_slight() else _coarse.arrays(basis)


static func empty_surface() -> Array:
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	surface[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	surface[Mesh.ARRAY_TANGENT] = PackedFloat32Array()
	surface[Mesh.ARRAY_COLOR] = PackedColorArray()
	surface[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	surface[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	surface[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return surface


static func mesh_of(surface: Array) -> ArrayMesh:
	if surface[Mesh.ARRAY_VERTEX].is_empty():
		return null
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	made.surface_set_material(0, FarLook.material())
	return made


## Puts `more` into `surface`, moved by `off`.
static func append(surface: Array, more: Array, off: Vector3) -> void:
	var first: int = surface[Mesh.ARRAY_VERTEX].size()
	surface[Mesh.ARRAY_VERTEX].append_array(
		Transform3D(Basis.IDENTITY, off) * (more[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	)
	for what: int in [
		Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV,
		Mesh.ARRAY_TEX_UV2,
	]:
		surface[what].append_array(more[what])
	_add_indices(surface, more, first)


static func _add_indices(surface: Array, more: Array, first: int) -> void:
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	for index: int in more[Mesh.ARRAY_INDEX] as PackedInt32Array:
		indices.append(first + index)
	surface[Mesh.ARRAY_INDEX] = indices


## Whether its plain mesh is its own outline.
func _is_slight() -> bool:
	return _coarse_triangles == 0 or _count <= _coarse_triangles


func _look_at_pieces() -> bool:
	var left: int = LOOKS_A_STEP
	while _next < _pieces.size() and left > 0:
		var piece: SceneryPiece = _pieces[_next]
		if not FarLook.has_looked_at(piece.module):
			FarLook.look_at(piece.module)
			return false
		var boxes: Array[ScenerySolid] = SceneryKit.far_boxes(piece, _least)
		_boxes.append(boxes)
		for solid: ScenerySolid in boxes:
			_count += FarLook.triangles_of(solid)
		left -= maxi(boxes.size(), 1)
		_next += 1
		if _least < FarLook.LEAST and _count > _most_triangles * MOST_TIMES:
			# Once more, now that it is known to be no slight place.
			_least = FarLook.LEAST
			_boxes.clear()
			_count = 0
			_next = 0
	if _next < _pieces.size():
		return false
	_plan()
	return true


func _plan() -> void:
	_next = 0
	var is_whole: bool = _count <= _most_triangles
	if is_whole:
		_works.append(_draw_boxes)
	if is_whole and _is_slight():
		return
	_works.append(_go_on.bind(_outline.add))
	if not is_whole:
		_works.append_array([
			_outline.merge.bind(_most_triangles), _outline.draw.bind(_mesh, _most_triangles),
		])
	if not _is_slight():
		_works.append_array([
			_outline.merge.bind(_coarse_triangles),
			_outline.draw.bind(
				_coarse, _coarse_triangles, FarOutline.SETTINGS.most_times
			),
		])


func _draw_boxes() -> bool:
	return _go_on(func(piece: SceneryPiece, boxes: Array[ScenerySolid]) -> void:
		for solid: ScenerySolid in boxes:
			FarLook.add(_mesh, piece, solid))


## Has `with` see to a few more pieces and their boxes. Returns whether those
## were the last: then the next goes through them from the first.
func _go_on(with: Callable) -> bool:
	var left: int = boxes_a_step
	while _next < _pieces.size() and left > 0:
		with.call(_pieces[_next], _boxes[_next])
		left -= maxi(_boxes[_next].size(), 1)
		_next += 1
	if _next < _pieces.size():
		return false
	_next = 0
	return true
