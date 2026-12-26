class_name SiteMesh
extends RefCounted
## Joins pieces of scenery into as few meshes as they have materials, a little
## at a time: a place of a hundred stones is then a handful of draws. From
## arrays only; nothing is read back from a mesh, which would wait for the
## graphics card.
##
## Each step builds a part of one piece, takes a finished one in or hands one
## surface over to be drawn. The meshes are in the frame the pieces are in.

## What casts the shadow lies this far inside what is seen, m: or a face would
## stand half in the shadow of itself.
const SHADOW_INSIDE: float = 0.04
## No thinner than this, whatever is taken off it, m.
const LEAST_HALF: float = 0.012
## So many corners may be taken in in one step, or one piece with more.
const CORNERS_PER_STEP: int = 1200
const BOXES_PER_STEP: int = 12
## The most pixels in a row that an Image takes.
const ROW: int = 16384

## How many triangles the far mesh and the shadow may have. What shows least
## is left out first. More than this for a yard full of buildings.
var most_plain_triangles: int = 300
## Pieces that somebody else draws near by, with their shadow: the wind moves
## them (AirMovers). From afar they stand among the others.
var moving: Array[SceneryPiece] = []

var _pieces: Array[SceneryPiece]
var _next: int = 0
var _near: Dictionary[StringName, Array] = {}
var _near_meshes: Dictionary[StringName, ArrayMesh] = {}
var _far_mesh: ArrayMesh
var _shadow_mesh: ArrayMesh
var _shadow: KitMesh
## Which of `_plains` come first, those that show most.
var _order: Array[int] = []
var _count: int = 0
## Every box of every piece as it is from far off, with that piece.
var _plains: Array[ScenerySolid] = []
var _owners: Array[SceneryPiece] = []
var _is_done: bool = false


func _init(pieces: Array[SceneryPiece]) -> void:
	_pieces = pieces


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if _shadow == null and _next < _pieces.size():
		_step_pieces()
	elif not _near.is_empty():
		var id: StringName = _near.keys()[0]
		_near_meshes[id] = _commit(_near[id], SceneryMaterials.of(id))
		_near.erase(id)
	elif not _is_done:
		_is_done = _step_shadow()
	return _is_done


## Does all that is left.
func finish() -> void:
	while not step():
		pass


func is_done() -> bool:
	return _is_done


## What is seen from near by: one mesh for each material, by its id. Whole
## once is_done(), as are the others. None of them casts a shadow.
func near_meshes() -> Dictionary[StringName, ArrayMesh]:
	return _near_meshes


## What casts the shadow of all of it, drawn SHADOWS_ONLY; null for nothing.
func shadow_mesh() -> ArrayMesh:
	return _shadow_mesh


## What is seen from far off, a single surface; null for nothing. Made when it
## is first asked for: a place out in the land has its own (FarJoin).
func far_mesh() -> ArrayMesh:
	if _far_mesh == null and _is_done:
		_make_far()
	return _far_mesh


## Builds a part of the next piece, or takes in as many as are built and fit
## into one step.
func _step_pieces() -> void:
	var corners: int = 0
	while _next < _pieces.size() and corners < CORNERS_PER_STEP:
		if not SceneryKit.is_drawn(_pieces[_next]):
			if corners == 0:
				SceneryKit.draw_part(_pieces[_next])
			return
		corners += _take(_pieces[_next])
		_next += 1


## Returns how many corners it has.
func _take(piece: SceneryPiece) -> int:
	var corners: int = 0
	var parts: Dictionary[StringName, Array] = {}
	if piece not in moving:
		parts = SceneryKit.arrays(piece)
	for id: StringName in parts:
		if not _near.has(id):
			_near[id] = _empty()
		_join(_near[id], parts[id], piece.at)
		corners += parts[id][Mesh.ARRAY_VERTEX].size()
	for plain: ScenerySolid in SceneryKit.plains(piece):
		_plains.append(plain)
		_owners.append(piece)
	return corners


## Puts what casts the shadow together out of the plain boxes, the largest
## first. Returns whether that was the last of it.
func _step_shadow() -> bool:
	if _shadow == null:
		_shadow = KitMesh.new(0)
		_put_in_order()
		_count = _count_plains()
		_next = 0
		return false
	for place: int in range(_next, mini(_next + BOXES_PER_STEP, _count)):
		if _owners[_order[place]] in moving:
			continue
		var solid: ScenerySolid = _plains[_order[place]]
		var half: Vector3 = (solid.half - Vector3.ONE * SHADOW_INSIDE).max(Vector3.ONE * LEAST_HALF)
		FarLook.shape(_shadow, solid, half)
	_next += BOXES_PER_STEP
	if _next < _count:
		return false
	_next = _pieces.size()
	_shadow_mesh = _commit(_shadow.arrays(), SceneryMaterials.of(SceneryMaterials.MASONRY))
	return true


func _put_in_order() -> void:
	var shows: PackedFloat32Array = PackedFloat32Array()
	for plain: ScenerySolid in _plains:
		_order.append(shows.size())
		shows.append(SceneryKit.shows(plain))
	_order.sort_custom(func(a: int, b: int) -> bool:
		return shows[a] > shows[b] if shows[a] != shows[b] else a < b)


## How many of them, in their order, there are triangles for.
func _count_plains() -> int:
	var left: int = most_plain_triangles
	for place: int in _order.size():
		left -= FarLook.triangles_of(_plains[_order[place]])
		if left < 0:
			return place
	return _order.size()


## Of the same boxes as the shadow.
func _make_far() -> void:
	var far: KitMesh = KitMesh.new(0)
	for place: int in _count:
		var solid: ScenerySolid = _plains[_order[place]]
		var piece: SceneryPiece = _owners[_order[place]]
		if SceneryKit.shows(solid) >= FarLook.LEAST:
			FarLook.add(far, piece, solid)
	_far_mesh = _commit(far.arrays(), FarLook.material())


## Adds the surface `more`, which stands at `at`, to `into`.
static func _join(into: Array, more: Array, at: Transform3D) -> void:
	var first: int = into[Mesh.ARRAY_VERTEX].size()
	var turn: Transform3D = Transform3D(at.basis, Vector3.ZERO)
	var indices: PackedInt32Array = more[Mesh.ARRAY_INDEX].duplicate()
	if first > 0:
		for index: int in indices.size():
			indices[index] += first
	into[Mesh.ARRAY_VERTEX].append_array(at * (more[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	into[Mesh.ARRAY_NORMAL].append_array(turn * (more[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	into[Mesh.ARRAY_TANGENT].append_array(_turned(more[Mesh.ARRAY_TANGENT], turn))
	into[Mesh.ARRAY_COLOR].append_array(more[Mesh.ARRAY_COLOR])
	into[Mesh.ARRAY_TEX_UV].append_array(more[Mesh.ARRAY_TEX_UV])
	into[Mesh.ARRAY_TEX_UV2].append_array(more[Mesh.ARRAY_TEX_UV2])
	into[Mesh.ARRAY_INDEX].append_array(indices)


## Tangents are four numbers each, the last always 1. An Image drops that and
## puts it back many times faster than a loop here could.
static func _turned(tangents: PackedFloat32Array, turn: Transform3D) -> PackedFloat32Array:
	var count: int = tangents.size() / 4
	var made: PackedFloat32Array = PackedFloat32Array()
	for from: int in range(0, count, ROW):
		var wide: int = mini(count - from, ROW)
		var four: PackedByteArray = tangents.slice(from * 4, (from + wide) * 4).to_byte_array()
		var image: Image = Image.create_from_data(wide, 1, false, Image.FORMAT_RGBAF, four)
		image.convert(Image.FORMAT_RGBF)
		var head: PackedByteArray = PackedInt32Array(
			[TYPE_PACKED_VECTOR3_ARRAY, wide]
		).to_byte_array()
		var ways: PackedVector3Array = bytes_to_var(head + image.get_data())
		ways = turn * ways
		image = Image.create_from_data(wide, 1, false, Image.FORMAT_RGBF, ways.to_byte_array())
		image.convert(Image.FORMAT_RGBAF)
		made.append_array(image.get_data().to_float32_array())
	return made


static func _empty() -> Array:
	var into: Array = []
	into.resize(Mesh.ARRAY_MAX)
	into[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	into[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	into[Mesh.ARRAY_TANGENT] = PackedFloat32Array()
	into[Mesh.ARRAY_COLOR] = PackedColorArray()
	into[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	into[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	into[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return into


static func _commit(arrays: Array, material: Material) -> ArrayMesh:
	if arrays.is_empty() or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return null
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh
