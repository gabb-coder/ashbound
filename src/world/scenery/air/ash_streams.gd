class_name AshStreams
extends Node3D
## Dust the gusts drive over the ground round the eye, for this peer's own
## picture. One draw for all the streams; a whirl is a second while there is
## one. The wind is everybody's (Gusts); which stream runs where is not, and
## does not matter. Does nothing where nothing is drawn (headless).

const HEADLESS: String = "headless"
const LONG_PIECES: int = 10
const ACROSS_PIECES: int = 3
const FROM_SEED: int = 27
const QUIETS: int = 3
## In place of a quiet place where there are fewer.
const NOWHERE: Vector4 = Vector4(0.0, 0.0, -2.0, 1.0)
## Higher and lower than any ground in the picture's square, m.
const TALL: float = 400.0
## A shader's numbers are short: its clock begins again after so long, s.
const WRAPS: float = 3600.0
## In its first frames all of it is drawn, though nothing of it shows: a
## browser stops for a moment at a shader it has not used yet, and that is not
## to be in the middle of a gust.
const WARM_FRAMES: int = 3

@export var settings: AshSettings = preload("res://src/world/scenery/air/default_ash.tres")
@export var air: AirSettings = preload("res://src/world/scenery/air/default_air.tres")
@export var in_browser: bool = OS.has_feature("web")

var _ground: AshGround
var _streams: MultiMeshInstance3D
var _look: ShaderMaterial = ShaderMaterial.new()
var _whirl: AshWhirl
var _warm_left: int = WARM_FRAMES
## How far each sort of stream has been carried, within one box, m.
var _carried: PackedVector2Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]


func _ready() -> void:
	if DisplayServer.get_name() == HEADLESS:
		set_process(false)
		return
	_ground = AshGround.new(settings)
	_look.shader = preload("res://src/world/scenery/air/ash_stream.gdshader")
	for parameter: StringName in [
		&"box", &"shortest", &"longest", &"rise", &"fades_from", &"fades_to", &"opacity",
		&"from_strength", &"full_strength", &"tint", &"ground_step",
	]:
		_look.set_shader_parameter(parameter, settings.get(parameter))
	_look.set_shader_parameter(&"toward", settings.gusts.toward)
	_streams = MultiMeshInstance3D.new()
	_streams.multimesh = streams(settings.web_count if in_browser else settings.count)
	_streams.material_override = _look
	_streams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streams.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var wide: float = settings.ground_side * settings.ground_step
	_streams.custom_aabb = AABB(Vector3(0.0, -TALL, 0.0), Vector3(wide, TALL * 2.0, wide))
	add_child(_streams)
	_whirl = AshWhirl.new(settings, air)
	add_child(_whirl)


func _process(delta: float) -> void:
	var land: ChunkManager = ChunkManager.active
	var camera: Camera3D = get_viewport().get_camera_3d()
	_streams.visible = false
	if land == null or camera == null:
		return
	var canonical: Vector3 = WorldOrigin.to_world(camera.global_position)
	var eye: Vector2 = Vector2(canonical.x, canonical.z)
	_ground.follow(eye, land.generator)
	var now: float = NetManager.session_time()
	_whirl.follow(now, eye, land)
	if _ground.picture == null:
		return
	var strength: float = Gusts.strength_at(now, eye, settings.gusts)
	_streams.visible = strength > settings.from_strength or _warm_left > 0
	if not _streams.visible:
		return
	if _warm_left > 0:
		_warm_left -= 1
		_whirl.show_unseen(camera)
	_carry(strength * delta)
	global_position = WorldOrigin.to_local(Vector3(_ground.corner.x, 0.0, _ground.corner.y))
	_look.set_shader_parameter(&"ground", _ground.picture)
	_look.set_shader_parameter(&"eye", eye - _ground.corner)
	_look.set_shader_parameter(&"anchor", _in_box(_ground.corner))
	_look.set_shader_parameter(&"strength", strength)
	_look.set_shader_parameter(&"seconds", fposmod(now, WRAPS))
	_look.set_shader_parameter(&"carried", _carried)
	_look.set_shader_parameter(&"quiet", _quiet_near(eye))


## The ribbons: each instance has four numbers of its own, where it is in the
## square, how large and how quick it is.
static func streams(count: int) -> MultiMesh:
	var ribbon: PlaneMesh = PlaneMesh.new()
	ribbon.size = Vector2.ONE
	ribbon.subdivide_width = LONG_PIECES - 1
	ribbon.subdivide_depth = ACROSS_PIECES - 1
	var made: MultiMesh = MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = ribbon
	made.instance_count = count
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = FROM_SEED
	for index: int in count:
		made.set_instance_transform(index, Transform3D.IDENTITY)
		made.set_instance_custom_data(
			index, Color(random.randf(), random.randf(), random.randf(), random.randf())
		)
	return made


## Carries them on by `run` s of the hardest wind.
func _carry(run: float) -> void:
	var way: Vector2 = settings.gusts.toward.normalized()
	for sort: int in _carried.size():
		_carried[sort] = _in_box(_carried[sort] + way * settings.speeds[sort] * run)


func _in_box(at: Vector2) -> Vector2:
	return at.posmod(settings.box)


## The quiet places nearest to `eye`, in the frame of the ground's picture.
func _quiet_near(eye: Vector2) -> PackedVector4Array:
	var places: Array[Vector3] = air.quiet_places.duplicate()
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return (
			eye.distance_to(Vector2(a.x, a.y)) - a.z < eye.distance_to(Vector2(b.x, b.y)) - b.z
		))
	var made: PackedVector4Array = PackedVector4Array()
	for index: int in mini(places.size(), QUIETS):
		var at: Vector2 = Vector2(places[index].x, places[index].y) - _ground.corner
		made.append(Vector4(at.x, at.y, places[index].z, settings.quiet_edge))
	while made.size() < QUIETS:
		made.append(NOWHERE)
	return made
