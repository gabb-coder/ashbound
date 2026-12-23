class_name StreamingCase
extends GutTest
## Shared by the tests of streamed ground: a ChunkManager of a known world, a
## log of what it loads and unloads, and players that are only positions.

const CHUNK: int = GroundFixtures.CHUNK
const LOCAL: int = NetManager.HOST_PEER_ID
const SEED: int = 77
## Steep ground, canonical chunk.
const FAR: Vector2i = Vector2i(10, 10)
## Physics ticks and frames after which all ground asked for must be there.
const ENOUGH_FRAMES: int = 600

var manager: ChunkManager
var loaded: Array[Vector2i] = []
var unloaded: Array[Vector2i] = []

var _seed_before: int


func before_each() -> void:
	_seed_before = GameState.ground_seed
	GameState.ground_seed = SEED
	GameState.clear_player_position(LOCAL)
	WorldOrigin.reset()
	loaded.clear()
	unloaded.clear()
	EventBus.chunk_loaded.connect(_on_chunk_loaded)
	EventBus.chunk_unloaded.connect(_on_chunk_unloaded)


func after_each() -> void:
	EventBus.chunk_loaded.disconnect(_on_chunk_loaded)
	EventBus.chunk_unloaded.disconnect(_on_chunk_unloaded)
	if is_instance_valid(manager):
		manager.free()
	manager = null
	NetManager.leave_game()
	for peer_id: int in GameState.get_player_ids():
		GameState.remove_player(peer_id)
	for peer_id: int in range(LOCAL, LOCAL + 10):
		GameState.clear_player_position(peer_id)
	GameState.ground_seed = _seed_before
	WorldOrigin.reset()


func stream() -> ChunkManager:
	manager = ChunkManager.new()
	add_child(manager)
	return manager


## The middle of chunk `coord` at the height of the ground, canonical.
func on_ground(coord: Vector2i, offset: Vector2 = Vector2.ZERO) -> Vector3:
	var at: Vector2 = (Vector2(coord) + Vector2.ONE * 0.5) * CHUNK + offset
	return Vector3(at.x, GroundFixtures.ground(SEED).ground_height(at.x, at.y), at.y)


func add_teammate(peer_id: int, at: Vector3) -> void:
	GameState.add_player(peer_id)
	GameState.set_player_position(peer_id, at)


## Runs the manager by hand until all it wants is there; returns how many
## frames that took.
func settle() -> int:
	for frame: int in ENOUGH_FRAMES:
		manager._physics_process(1.0 / 60.0)
		manager._process(1.0 / 60.0)
		if manager._missing.is_empty() and manager._job == null:
			return frame + 1
	fail_test("the ground was never finished")
	return ENOUGH_FRAMES


func _on_chunk_loaded(coord: Vector2i) -> void:
	loaded.append(coord)


func _on_chunk_unloaded(coord: Vector2i) -> void:
	unloaded.append(coord)
