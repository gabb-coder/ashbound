class_name StoryLevelCase
extends GutTest
## Shared by the tests of what the story puts into the yard: the real
## sandbox with the real story level in it, this peer its host. Without its
## director: the tests tell the yard by hand what the story does.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const FEEL: StoryFeel = preload("res://src/story/content/ch1/feel.tres")
const ME: int = NetManager.HOST_PEER_ID
## Long ago, s before now.
const LONG_AGO: float = 100.0

var _yard: Node3D
var _level: StoryLevel
## The sounds made, by the id of their set, with how loud they were.
var _heard: Array[StringName] = []
var _loudness: Array[float] = []


func before_each() -> void:
	WorldOrigin.reset()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	_heard.clear()
	_loudness.clear()
	EventBus.noise_made.connect(_note_noise)
	_enter_yard()


func after_each() -> void:
	EventBus.noise_made.disconnect(_note_noise)
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
	Story._messages.live.forget()
	WorldOrigin.reset()


## A fresh yard in the old one's place, as for someone who comes only now.
func _enter_yard() -> void:
	if is_instance_valid(_yard):
		_yard.free()
	_yard = SANDBOX_SCENE.instantiate()
	add_child_autofree(_yard)
	_level = (_yard.get_node("StoryLevelLoader") as StoryLevelLoader).get_level()
	_level.get_node("Director").free()


func _vent(id: StringName) -> Vent:
	return _level.get_place(id) as Vent


func _lid(index: int) -> Lid:
	return _level.get_node("Lids").get_child(index) as Lid


func _light(vent_name: String) -> OmniLight3D:
	return _yard.get_node("Scenery/%s/Light" % vent_name) as OmniLight3D


## How bright the ground glows at patch `index`, as it is drawn.
func _ground_heat(index: int) -> float:
	var ground: CSGBox3D = _yard.get_node("Ground")
	var drawn: ShaderMaterial = ground.material_override
	if drawn == null:
		drawn = ground.material
	return (drawn.get_shader_parameter(&"hot_spots") as PackedVector4Array)[index].w


## Puts lid `lid_id` on vent `id`, `ago` s ago.
func _set_lid(id: StringName, lid_id: StringName, ago: float = 0.0) -> void:
	Story.change({
		id: StoryState.LID_SET, StringName(id + ".lid"): lid_id,
		StringName(id + ".at"): NetManager.session_time() - ago,
	})


func _seal(id: StringName, ago: float = 0.0) -> void:
	Story.change({
		id: StoryState.LID_LIDDED, StringName(id + ".packed"): 1.0,
		StringName(id + ".at"): NetManager.session_time() - ago,
	})


## `peer_ids` have held E on `id` to the end.
func _complete(id: StringName, peer_ids: PackedInt32Array = [ME]) -> void:
	_level.get_holdable(id).completed.emit(peer_ids)


## `peer_ids` begin to hold E on `id`, as every peer is told of it.
func _hold(id: StringName, seconds: float, peer_ids: PackedInt32Array = [ME]) -> void:
	var now: float = NetManager.session_time()
	Story._messages.live.take_hold(id, peer_ids, now, now + seconds, false)


func _let_go(id: StringName, completed: bool = false) -> void:
	Story._messages.live.take_hold(id, [], 0.0, 0.0, completed)


func _note_noise(
	sound: SoundSet, _at: Vector3, loudness: float, _maker: int
) -> void:
	_heard.append(sound.id)
	_loudness.append(loudness)
