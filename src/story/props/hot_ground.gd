class_name HotGround
extends RefCounted
## The hot patches of the yard's ground, for the story to put out. It lays a
## copy of the ground's material over the ground, so the one free roam uses
## is never touched, and takes it off again when it is done.

## The ground's settings for them: canonical x and z, radius (m), brightness.
const SPOTS: StringName = &"hot_spots"
const COUNT: StringName = &"hot_spot_count"

var _ground: GeometryInstance3D
var _material: ShaderMaterial
## As free roam has them.
var _burning: PackedVector4Array


## `ground` is drawn with `material`.
func _init(ground: GeometryInstance3D, material: ShaderMaterial) -> void:
	_ground = ground
	_burning = _spots_of(material)
	_material = material.duplicate()
	_material.set_shader_parameter(SPOTS, _burning.duplicate())
	_ground.material_override = _material


## Which patch lies at `world_position` (canonical), -1 for none.
func patch_at(world_position: Vector3) -> int:
	for index: int in int(_material.get_shader_parameter(COUNT)):
		var spot: Vector4 = _burning[index]
		if Vector2(world_position.x - spot.x, world_position.z - spot.y).length() <= spot.z:
			return index
	return -1


## Patch `index` glows `heat` times as bright, and `reach` times as far out,
## as in free roam.
func set_patch(index: int, heat: float, reach: float) -> void:
	if index < 0:
		return
	var spots: PackedVector4Array = _spots_of(_material)
	var lit: Vector4 = _burning[index]
	lit.z *= reach
	lit.w *= heat
	if spots[index] != lit:
		spots[index] = lit
		_material.set_shader_parameter(SPOTS, spots)


## How bright patch `index` is, against free roam.
func get_heat(index: int) -> float:
	var spots: PackedVector4Array = _spots_of(_material)
	return spots[index].w / _burning[index].w


## The ground is free roam's again.
func release() -> void:
	if is_instance_valid(_ground):
		_ground.material_override = null


## A copy: what a material hands out is its own array, and so may be another
## material's too.
static func _spots_of(material: ShaderMaterial) -> PackedVector4Array:
	return (material.get_shader_parameter(SPOTS) as PackedVector4Array).duplicate()
