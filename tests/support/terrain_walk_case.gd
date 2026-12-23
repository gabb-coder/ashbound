class_name TerrainWalkCase
extends StreamingCase
## Shared by the tests of the real player on streamed ground. Physics runs
## several times faster than the clock with ticks of the usual length, so the
## streaming has that much less time to keep up than in the game.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const HASTE: int = 8
const TICKS: int = 60
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint", &"crouch",
]
## The brow of a cliff of 54 degrees and 29 m, canonical. It falls toward -z.
const BROW: Vector2 = Vector2(-2412.0, -546.0)
## Hills with some ground too steep to stand on, canonical, and a way over them.
const HILLS: Vector2 = Vector2(1000.0, -380.0)
const OVER_HILLS: Vector2 = Vector2(0.4, -1.0)

var player: Player
## Ids of the sounds made, with how often.
var heard: Dictionary[StringName, int] = {}
## The physics frame the last one was made in.
var heard_in_frame: int = 0


func before_each() -> void:
	super()
	heard.clear()
	EventBus.noise_made.connect(_on_noise_made)
	Engine.physics_ticks_per_second = TICKS * HASTE
	Engine.time_scale = HASTE


func after_each() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = TICKS
	# Its stamps ran ahead of the clock, and never go back by themselves.
	Combat.lag_compensation._clock.reset()
	EventBus.noise_made.disconnect(_on_noise_made)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	if is_instance_valid(player):
		player.free()
	player = null
	super()


## The player at rest on the ground at `at` (canonical x and z), facing
## `heading` (x and z).
func arrive(at: Vector2, heading: Vector2) -> void:
	if manager == null:
		stream()
	player = PLAYER_SCENE.instantiate()
	add_child(player)
	face(heading)
	player.place(Vector3(at.x, height_at(at) + 0.3, at.y))


func face(heading: Vector2) -> void:
	player.rotation.y = atan2(-heading.x, -heading.y)


func hold(action: StringName, pressed: bool = true) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func ticks(count: int) -> void:
	for _tick: int in count:
		await get_tree().physics_frame


func height_at(at: Vector2) -> float:
	return manager.ground_height(Vector3(at.x, 0.0, at.y))


## How far the feet are above the ground, m.
func clearance() -> float:
	var at: Vector3 = player.get_world_position()
	return at.y - manager.ground_height(at)


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, _maker: int) -> void:
	heard[sound.id] = heard.get(sound.id, 0) + 1
	heard_in_frame = Engine.get_physics_frames()
