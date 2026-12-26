class_name AshWhirl
extends MeshInstance3D
## Now and then a small whirl of dust gets up some way off, runs with the
## wind and dies down. Whether there is one, and where, is worked out from
## the session clock; where it gets up is looked for from the eye, once.

const ROUND: int = 14
const HIGH: int = 6
const LIFTS: float = 0.25

var _settings: AshSettings
var _air: AirSettings
var _look: ShaderMaterial = ShaderMaterial.new()
## The stretch of time last looked at, and where its whirl got up: canonical
## x and z, INF for none.
var _number: int = -1
var _from: Vector2 = Vector2.INF


func _init(by: AshSettings, air: AirSettings) -> void:
	_settings = by
	_air = air
	mesh = _cone()
	_look.shader = preload("res://src/world/scenery/air/ash_whirl.gdshader")
	_look.set_shader_parameter(&"tint", by.tint)
	_look.set_shader_parameter(&"size", by.whirl_size)
	_look.set_shader_parameter(&"opacity", by.whirl_opacity)
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-2.0, 0.0, -2.0), Vector3(4.0, by.whirl_size.y, 4.0))
	visible = false


func follow(now: float, eye: Vector2, land: ChunkManager) -> void:
	var number: int = floori(now / _settings.whirl_every)
	var age: float = now - number * _settings.whirl_every
	if number != _number:
		_number = number
		_from = _start(number, eye)
	visible = _from.is_finite() and age < _settings.whirl_lasts
	if not visible:
		return
	var at: Vector2 = _from + _settings.gusts.toward.normalized() * _settings.whirl_speed * age
	var canonical: Vector3 = Vector3(at.x, 0.0, at.y)
	canonical.y = land.ground_height(canonical)
	global_position = WorldOrigin.to_local(canonical)
	var share: float = age / _settings.whirl_lasts
	_look.set_shader_parameter(&"life", smoothstep(0.0, LIFTS, share) * (1.0 - smoothstep(0.6, 1.0, share)))
	_look.set_shader_parameter(&"seconds", age)


## Is drawn before `camera` in this frame, but not to be seen.
func show_unseen(camera: Camera3D) -> void:
	if visible:
		return
	visible = true
	global_position = camera.global_position - camera.global_basis.z * _settings.whirl_near
	_look.set_shader_parameter(&"life", 0.0)


## Where the whirl of stretch `number` gets up for an eye at `eye`; INF for
## none, or where the story wants it still.
func _start(number: int, eye: Vector2) -> Vector2:
	if Gusts.chance(number, 6) >= _settings.whirl_share:
		return Vector2.INF
	var way: Vector2 = Vector2.from_angle(TAU * Gusts.chance(number, 7))
	var at: Vector2 = eye + way * lerpf(
		_settings.whirl_near, _settings.whirl_far, Gusts.chance(number, 8)
	)
	var end: Vector2 = at + _settings.gusts.toward.normalized() * _settings.whirl_speed * _settings.whirl_lasts
	return Vector2.INF if _air.is_quiet(at) or _air.is_quiet(end) else at


static func _cone() -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for row: int in HIGH + 1:
		for side: int in ROUND + 1:
			points.append(Vector3.ZERO)
			uvs.append(Vector2(float(side) / ROUND, float(row) / HIGH))
			if row < HIGH and side < ROUND:
				var at: int = row * (ROUND + 1) + side
				var over: int = at + ROUND + 1
				indices.append_array([at, over, at + 1, at + 1, over, over + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
