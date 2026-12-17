class_name Tracer
extends Node3D
## The glowing streak of a tracer round in flight. The round simulator tells
## it where the round is each physics step; it draws the streak between
## steps, trailing behind the round, and lets it burn out where the round
## stops. Purely cosmetic. Positions are in local (scene) space.

## Above this much vertical aim, "up" cannot be used to orient the streak.
const VERTICAL_LIMIT: float = 0.99

## How much of the round's flight the streak covers, s: its length is the
## distance flown in this time.
@export var streak_seconds: float = 0.012
## Width of the streak up close, m.
@export var thickness: float = 0.03
## Smallest angle the streak's width fills as seen from the camera, in
## milliradians. A burning tracer reads as glare, not as its real size, so
## far off it is widened to stay this big on screen. An exception to real
## scale, for readability: without it the round cannot be seen past ~10 m.
@export var glare_milliradians: float = 3.5
## How long the streak takes to burn out once the round has stopped, s.
@export var fade_seconds: float = 0.06
## Streaks shorter than this are not drawn, m.
@export var minimum_length: float = 0.05

## Where the streak began: it never reaches back past here.
var _start: Vector3 = Vector3.ZERO
## The round's place at the last two physics steps it moved on.
var _previous: Vector3 = Vector3.ZERO
var _current: Vector3 = Vector3.ZERO
var _moved_on_frame: int = -1
var _speed: float = 0.0
var _length: float = 0.0
var _width: float = 0.0
## 1 while flying, falling to 0 as the streak burns out.
var _burn: float = 1.0
var _finished: bool = false

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	visible = false
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)


## Places the streak at the muzzle. Call once the tracer is in the tree.
func start(muzzle: Vector3) -> void:
	_start = muzzle
	_previous = muzzle
	_current = muzzle


## The round is now at `head`, moving at `speed` m/s.
func fly_to(head: Vector3, speed: float) -> void:
	_previous = _current
	_current = head
	_speed = speed
	_moved_on_frame = Engine.get_physics_frames()


## The round stopped at `head`: the streak runs on to there and burns out.
func finish(head: Vector3, speed: float) -> void:
	fly_to(head, speed)
	_finished = true


func is_finished() -> bool:
	return _finished


## Where the front of the streak is drawn this frame.
func get_head() -> Vector3:
	if Engine.get_physics_frames() != _moved_on_frame:
		return _current
	return _previous.lerp(_current, Engine.get_physics_interpolation_fraction())


## Length of the streak as last drawn, m.
func get_length() -> float:
	return _length


## Width of the streak as last drawn, m.
func get_width() -> float:
	return _width


func _process(delta: float) -> void:
	var head: Vector3 = get_head()
	if _finished and head.is_equal_approx(_current):
		_burn -= delta / fade_seconds
		if _burn <= 0.0:
			queue_free()
			return
	var behind: Vector3 = head - _start
	_length = minf(_speed * streak_seconds, behind.length()) * _burn
	visible = _length >= minimum_length
	if not visible:
		return
	var direction: Vector3 = _previous.direction_to(_current)
	if direction.is_zero_approx():
		direction = behind.normalized()
	var up: Vector3 = Vector3.RIGHT if absf(direction.y) > VERTICAL_LIMIT else Vector3.UP
	global_transform = Transform3D(
		Basis.looking_at(direction, up), head - direction * (_length * 0.5)
	)
	_width = _width_seen_from(get_viewport().get_camera_3d(), head) * _burn
	_mesh.scale = Vector3(_width, _width, _length)


func _width_seen_from(camera: Camera3D, head: Vector3) -> float:
	if camera == null:
		return thickness
	var glare: float = camera.global_position.distance_to(head) * glare_milliradians * 0.001
	return maxf(thickness, glare)


func _on_world_origin_shifted(shift: Vector3) -> void:
	_start -= shift
	_previous -= shift
	_current -= shift
