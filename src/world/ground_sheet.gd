class_name GroundSheet
extends MultiMeshInstance3D
## Many tiles of ground, or parts of them, in one draw. Stands at the canonical
## origin like the TerrainView above it, and what lies in it is canonical.

## All drawn ground is on this layer alone. In the browser every lamp that
## touches an object is worked out for each of its pixels, eight at the most,
## and here the object is the whole land: lamps that stand on the level's own
## ground leave this layer out.
const RENDER_LAYER: int = 1 << 12
## Numbers there are for one tile: its place, and four of its own.
const EACH: int = 16

var _count: int = 0


func _init(mesh: Mesh, look: Material, casts: ShadowCastingSetting) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	material_override = look
	cast_shadow = casts
	layers = RENDER_LAYER
	visible = false


## Draws `floats`, EACH numbers for every one, and nothing else. All of it lies
## in `box`. The room there is grows and is never given back.
func lay(floats: PackedFloat32Array, box: AABB) -> void:
	_count = floats.size() / EACH
	visible = _count > 0
	if not visible:
		return
	if _count > multimesh.instance_count:
		multimesh.instance_count = nearest_po2(_count)
	floats.resize(multimesh.instance_count * EACH)
	# Said before the buffer, or the engine goes through all of it for a box.
	multimesh.custom_aabb = box
	custom_aabb = box
	multimesh.buffer = floats
	multimesh.visible_instance_count = _count


## How many tiles or parts it draws.
func count() -> int:
	return _count


## What the shader is told of one: `corner` its lowest corner, canonical x and
## z, and what `own` says (terrain_shape.gdshaderinc).
static func floats_of(corner: Vector2, own: Vector4) -> PackedFloat32Array:
	return PackedFloat32Array([
		1.0, 0.0, 0.0, corner.x, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, corner.y,
		own.x, own.y, own.z, own.w,
	])
