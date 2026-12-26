class_name ScatterSheet
extends MultiMeshInstance3D
## Many instances of one mesh in one draw, whose room is kept from one filling
## to the next: it grows where it has to and is never given back, so that
## travelling makes no garbage. There is room for two fillings: one is drawn
## while the other is made, so that the sheets of a ring can be filled one after
## the other and change over together.
##
## Stands at the canonical origin, and its instances are canonical.

const EACH: int = ScatterKit.FLOATS_EACH

## How far the largest instance reaches from its foot, m.
var _girth: AABB
var _spare: float
var _floats: PackedFloat32Array = PackedFloat32Array()
var _area: Rect2
var _low: float = INF
var _high: float = -INF
## The filling that is not drawn, and how much of it there is.
var _next: MultiMesh
var _next_count: int = 0


## `largest`: the box round the largest instance there may be, foot at the
## origin. `spare`: room for this many more than needed, as a share.
func _init(mesh: Mesh, material: Material, largest: AABB, spare: float) -> void:
	var across: float = Vector2(
		maxf(absf(largest.position.x), absf(largest.end.x)),
		maxf(absf(largest.position.z), absf(largest.end.z)),
	).length()
	_girth = AABB(
		Vector3(-across, minf(largest.position.y, 0.0), -across),
		Vector3(across * 2.0, largest.end.y - minf(largest.position.y, 0.0), across * 2.0),
	)
	_spare = spare
	multimesh = _filling_of(mesh)
	_next = _filling_of(mesh)
	material_override = material
	layers = SceneryViewSettings.RENDER_LAYER
	visible = false


func begin() -> void:
	_floats.clear()
	_low = INF
	_high = -INF


## Adds instances that all lie in `area` and stand between `low` and `high` m.
func add(more: PackedFloat32Array, area: Rect2, low: float, high: float) -> void:
	_area = area if _floats.is_empty() else _area.merge(area)
	_low = minf(_low, low)
	_high = maxf(_high, high)
	_floats.append_array(more)


## How many were added since begin().
func gathered() -> int:
	return _floats.size() / EACH


## Fills what is not drawn with what was added since begin(), none of it
## further than `to` from `eye`. It is drawn from change_over() on.
func finish(eye: Vector2, to: float) -> void:
	_next_count = _floats.size() / EACH
	if _next_count == 0:
		return
	var room: int = _next.instance_count
	if _next_count > room:
		room = nearest_po2(ceili(_next_count * (1.0 + _spare)))
		_next.instance_count = room
	_floats.resize(room * EACH)
	# Said before the buffer, or the engine goes through all of it for a box.
	var seen: Rect2 = _area.intersection(Rect2(eye - Vector2.ONE * to, Vector2.ONE * to * 2.0))
	_next.custom_aabb = AABB(
		Vector3(seen.position.x, _low, seen.position.y) + _girth.position,
		Vector3(seen.size.x, _high - _low, seen.size.y) + _girth.size,
	)
	_next.buffer = _floats
	_next.visible_instance_count = _next_count


func change_over() -> void:
	visible = _next_count > 0
	if not visible:
		multimesh.visible_instance_count = 0
		return
	var drawn: MultiMesh = multimesh
	multimesh = _next
	custom_aabb = multimesh.custom_aabb
	_next = drawn


func empty() -> void:
	multimesh.visible_instance_count = 0
	visible = false


func shown() -> int:
	return maxi(multimesh.visible_instance_count, 0)


func triangles_each() -> int:
	return triangles_of(multimesh.mesh)


static func triangles_of(mesh: Mesh) -> int:
	var count: int = 0
	for surface: int in mesh.get_surface_count() if mesh is ArrayMesh else 0:
		var indices: int = (mesh as ArrayMesh).surface_get_array_index_len(surface)
		if indices == 0:
			indices = (mesh as ArrayMesh).surface_get_array_len(surface)
		count += indices / 3
	return count


static func _filling_of(mesh: Mesh) -> MultiMesh:
	var made: MultiMesh = MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = mesh
	return made
