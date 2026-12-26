class_name FarMeasure
extends RefCounted
## Measures what a module of the kit is drawn with, for FarLook: its colour, by
## how readily it burns, and the ash that lies on it.

## So many faces of a module are looked at for its colour.
const FACES: int = 160
const CORNERS: int = 3
## What of a module burns is told apart in so many shares.
const BURNS: int = 8
## How burnt a surface has to be, in the middle of its photo, to begin to
## scorch and be scorched through, and the same for coal: as
## scenery_surface.gdshader has it, over all the hollows of the photo.
const SCORCHED: Vector2 = Vector2(0.05, 0.5)
const COAL: Vector2 = Vector2(0.3, 0.7)
## Its scorch_color and char_color.
const SCORCH: Vector3 = Vector3(0.42, 0.36, 0.31)
const CHAR: Vector3 = Vector3(0.0135, 0.0128, 0.0124)
const LUMA: Vector3 = Vector3(0.2126, 0.7152, 0.0722)
## What leans less than this holds ash: the upward part of its normal.
const LEVEL: float = 0.4

## The mean albedo of each material, linear.
static var _albedos: Dictionary[StringName, Vector3] = {}


## The colour of a surface times its area, which is w, by how burnt it is.
static func colors_of(surface: Array, albedo: Vector3) -> Array[Vector4]:
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = surface[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var step: int = maxi(indices.size() / CORNERS / FACES, 1)
	var sums: Array[Vector4] = []
	sums.resize(BURNS)
	for first: int in range(0, indices.size(), step * CORNERS):
		var a: Vector3 = points[indices[first]]
		var size: float = (points[indices[first + 1]] - a).cross(
			points[indices[first + 2]] - a
		).length() * step
		var color: Color = colors[indices[first]]
		var share: int = mini(int(color.a * BURNS), BURNS - 1)
		sums[share] += Vector4(
			color.r * albedo.x, color.g * albedo.y, color.b * albedo.z, 1.0
		) * size
	return sums


## The ash on what faces up times its area, and that area.
static func ash_on(surface: Array) -> Vector2:
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var weather: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var step: int = maxi(indices.size() / CORNERS / FACES, 1)
	var sum: Vector2 = Vector2.ZERO
	for first: int in range(0, indices.size(), step * CORNERS):
		var corner: int = indices[first]
		if normals[corner].y < LEVEL:
			continue
		var size: float = (points[indices[first + 1]] - points[corner]).cross(
			points[indices[first + 2]] - points[corner]
		).length()
		sum += Vector2(weather[corner].x, 1.0) * size
	return sum


## `sum` once it is as burnt as `burn`.
static func burnt(sum: Vector4, burn: float) -> Vector4:
	var own: Vector3 = Vector3(sum.x, sum.y, sum.z)
	own = own.lerp(own * SCORCH, smoothstep(SCORCHED.x, SCORCHED.y, burn))
	own = own.lerp(CHAR * sum.w, smoothstep(COAL.x, COAL.y, burn))
	return Vector4(own.x, own.y, own.z, sum.w)


## As scenery_surface.gdshader works it out, for a photo that is its own mean.
static func albedo_of(id: StringName) -> Vector3:
	if not _albedos.has(id):
		var of: ShaderMaterial = SceneryMaterials.of(id)
		var mean: Vector3 = of.get_shader_parameter(&"photo_mean")
		var kept: float = lerpf(1.0, _number(of, &"saturation"), _number(of, &"photo_contrast"))
		var grey: Vector3 = Vector3.ONE * mean.dot(LUMA)
		_albedos[id] = grey.lerp(mean, kept) * (of.get_shader_parameter(&"albedo_gain") as Vector3)
	return _albedos[id]


## What a material says, or 1, which the shader has for both, if it says
## nothing.
static func _number(of: ShaderMaterial, uniform: StringName) -> float:
	var said: Variant = of.get_shader_parameter(uniform)
	return said if said != null else 1.0
