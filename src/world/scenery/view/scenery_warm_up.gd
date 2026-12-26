class_name SceneryWarmUp
extends Node3D
## Has the graphics card see every sort of scenery once while nobody can: a
## browser stops for as long as a second when something is drawn with a shader
## it has not used yet, or not in that way. One small thing of each material,
## by itself and as one of many, casting shadows, in plain sunlight and beside
## a lamp, stands before the eye for some frames.

## Between the things, in their own sizes.
const SPACING: float = 1.5
## From what is in sunlight alone to what the lamp shines on.
const LAMP_REACH: float = 0.3

var _settings: SceneryViewSettings
var _frames_left: int
var _next: int = 0


func _init(settings: SceneryViewSettings) -> void:
	_settings = settings
	_frames_left = settings.warm_frames


## Readies one more material. Returns whether that was the last.
func step() -> bool:
	var ids: Array[StringName] = SceneryMaterials.ids()
	if _next < ids.size():
		_add(SceneryMaterials.of(ids[_next]), _next)
		_next += 1
		if _next == ids.size():
			_add_lamp()
	return _next == ids.size()


## Stands before `camera` for this frame. For every frame that is drawn.
func show_to(camera: Camera3D) -> void:
	if is_done() or _next < SceneryMaterials.ids().size():
		return
	var before: Vector3 = Vector3.FORWARD * maxf(_settings.warm_distance, camera.near * 2.0)
	global_transform = camera.global_transform * Transform3D(
		Basis.from_scale(Vector3.ONE * _settings.warm_size), before
	)
	_frames_left -= 1
	if _frames_left < 0:
		_frames_left = 0
		_clear()


## Whether it has to be drawn now.
func is_shown() -> bool:
	return get_child_count() > 0 and _next == SceneryMaterials.ids().size()


## Whether the last of its frames is over.
func is_done() -> bool:
	return _frames_left <= 0 and get_child_count() == 0


func _add(material: ShaderMaterial, index: int) -> void:
	var block: ArrayMesh = SceneryBlocks.mesh()
	for is_lit: bool in [false, true]:
		var at: Vector3 = Vector3(index * SPACING, 0.0, 0.0)
		if is_lit:
			at.z = -_settings.warm_distance / _settings.warm_size
		var one: MeshInstance3D = MeshInstance3D.new()
		one.mesh = block
		one.material_override = material
		one.position = at
		_add_figure(one)
		var many: MultiMeshInstance3D = MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.use_colors = true
		many.multimesh.use_custom_data = true
		many.multimesh.mesh = block
		many.multimesh.instance_count = 1
		many.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		many.material_override = material
		many.position = at + Vector3.UP * SPACING
		_add_figure(many)


func _add_figure(figure: GeometryInstance3D) -> void:
	figure.layers = SceneryViewSettings.RENDER_LAYER
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(figure)


func _add_lamp() -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = LAMP_REACH
	lamp.light_cull_mask = SceneryViewSettings.RENDER_LAYER
	lamp.position = Vector3(
		SceneryMaterials.ids().size() * SPACING * 0.5, SPACING,
		-_settings.warm_distance / _settings.warm_size + SPACING
	)
	add_child(lamp)


func _clear() -> void:
	for child: Node in get_children():
		child.free()
