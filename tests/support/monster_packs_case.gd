class_name MonsterPacksCase
extends GutTest
## Shared by the MonsterPacks tests: the real sandbox with two dens of its
## own, a MonsterPacks set to bake it, the place every monster spawned
## started at, and branches of the tree that are clients.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const SPAWN: PackSpawnSettings = preload("res://src/enemies/default_pack_spawn.tres")
const DEN_GROUP: StringName = &"test_monster_packs_dens"
## The dens, where the sandbox's will stand, canonical. Sorted by name, the
## east den is den 0.
const DENS: Dictionary[String, Vector3] = {
	"DenNorth": Vector3(0.0, 0.0, -86.0), "DenEast": Vector3(52.0, 0.0, 34.0),
}
const EAST: int = 0
const NORTH: int = 1
## Shortened from the scene's, s.
const BAKE_DELAY: float = 0.1
const RESPAWN_SECONDS: float = 0.5
## A test stops waiting for the ground after this many physics frames.
const FRAME_LIMIT: int = 600
## A port nothing listens on, so a client there stays connecting.
const NOBODY_PORT: int = 47803
## How close a start is to the ground's own nearest point, m.
const ON_GROUND: float = 0.001

## Every monster spawned, by id: its canonical starting point.
var _starts: Dictionary[int, Vector3] = {}
## The tree branch a test made a client of, if any.
var _branch: Node = null


func before_each() -> void:
	WorldOrigin.reset()
	_starts.clear()
	EventBus.enemy_spawned.connect(_note_start)


func after_each() -> void:
	EventBus.enemy_spawned.disconnect(_note_start)
	GameState.clear_player_position(NetManager.local_player_id())
	WorldOrigin.reset()
	if is_instance_valid(_branch):
		_branch.multiplayer.multiplayer_peer.close()
		get_tree().set_multiplayer(null, _branch.get_path())
	_branch = null


func _note_start(id: int, _kind: StringName, at: Vector3) -> void:
	_starts[id] = at


## The sandbox with the two dens in DEN_GROUP, and packs under `parent`
## (this test when null) set to bake it.
func _packs(parent: Node = null) -> MonsterPacks:
	var level: Node3D = SANDBOX_SCENE.instantiate()
	for den_name: String in DENS:
		var den: Marker3D = Marker3D.new()
		den.name = den_name
		den.position = DENS[den_name]
		den.add_to_group(DEN_GROUP)
		level.add_child(den)
	add_child_autofree(level)
	var packs: MonsterPacks = MonsterPacks.new()
	packs.den_group = DEN_GROUP
	packs.bake_delay_seconds = BAKE_DELAY
	packs.respawn_seconds = RESPAWN_SECONDS
	(parent if parent != null else self).add_child(packs)
	autofree(packs)
	packs.nav_source = packs.get_path_to(level)
	return packs


func _ticks(seconds: float) -> int:
	return roundi(seconds * Engine.physics_ticks_per_second)


func _until_baked(packs: MonsterPacks) -> bool:
	for frame: int in FRAME_LIMIT:
		if packs.baker.is_ready():
			return true
		await wait_physics_frames(1)
	return packs.baker.is_ready()


func _starts_of(pack: Array[Monster]) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for monster: Monster in pack:
		points.append(_starts[monster.get_target_id()])
	return points


## A branch of the tree with a MultiplayerAPI of its own: a client still
## connecting, unless not `connecting` (then offline, and so its own host).
func _client_branch(connecting: bool = true) -> Node:
	_branch = Node.new()
	add_child_autofree(_branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), _branch.get_path())
	if connecting:
		_connect_nowhere(_branch)
	return _branch


func _connect_nowhere(branch: Node) -> void:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(peer.create_client("127.0.0.1", NOBODY_PORT), OK)
	branch.multiplayer.multiplayer_peer = peer


## The branch's session ends: it is alone, and so its own host.
func _end_session(branch: Node) -> void:
	branch.multiplayer.multiplayer_peer.close()
	branch.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	EventBus.session_ended.emit(&"test")
