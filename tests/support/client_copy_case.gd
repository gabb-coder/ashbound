class_name ClientCopyCase
extends GutTest
## Shared by the tests of movers crossing a real ENet connection inside this
## one process. The host is this process's own session (NetManager,
## /root/Combat). A client is a node with a MultiplayerAPI of its own,
## connected to the host, holding stand-ins for /root/NetManager and
## /root/Combat (tests/support) with real LagCompensation, Motion and
## PlayerHealth copies under the latter, so RPCs sent to those paths reach
## it as they would another process.

const TEST_PORT: int = 47796
const HOST: int = NetManager.HOST_PEER_ID
const FIRST_ID: int = 4000
const MOVER_AT: Vector3 = Vector3(3.0, 0.5, -5.0)
const MOVER_YAW: float = 0.5
const CONNECT_FRAMES: int = 120
## Long enough for several 20 Hz snapshots, s.
const STREAM_SECONDS: float = 0.5

var _client_root: Node
var _client_combat: StubCombat
var _client_lag: LagCompensation
var _client_motion: RecordingStream


## The client's MotionStream, noting each packet it takes in: [sent_at, ids].
class RecordingStream:
	extends MotionStream
	var packets: Array[Array] = []

	func _apply_motion(
		sent_at: float, ids: PackedInt64Array, positions: PackedVector3Array,
		yaws: PackedFloat32Array, aux: PackedFloat32Array,
	) -> void:
		packets.append([sent_at, ids])
		super(sent_at, ids, positions, yaws, aux)


func before_each() -> void:
	WorldOrigin.reset()
	assert_eq(NetManager.host_game(_port()), OK)
	_client_root = await _join("ClientPeer")
	_client_combat = _client_root.get_node("Combat")
	_client_lag = _client_combat.get_node("LagCompensation")
	_client_motion = _client_combat.get_node("Motion")


func after_each() -> void:
	for client: Node in _client_root.get_parent().get_children():
		if client.name.begins_with("ClientPeer"):
			client.multiplayer.multiplayer_peer.close()
			get_tree().set_multiplayer(null, client.get_path())
	NetManager.leave_game()
	WorldOrigin.reset()


## Connects a client copy named `label` to the host and returns its root once
## both ends see the connection.
func _join(label: String) -> Node:
	var root: Node = Node.new()
	root.name = label
	add_child_autofree(root)
	var stub: StubNetManager = StubNetManager.new()
	stub.name = "NetManager"
	root.add_child(stub)
	var combat: StubCombat = StubCombat.new()
	combat.name = "Combat"
	root.add_child(combat)
	var lag: LagCompensation = LagCompensation.new()
	lag.name = "LagCompensation"
	combat.add_child(lag)
	var motion: RecordingStream = RecordingStream.new()
	motion.name = "Motion"
	motion.lag_compensation = lag
	combat.add_child(motion)
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(peer.create_client("127.0.0.1", _port()), OK)
	var api: SceneMultiplayer = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, root.get_path())
	api.multiplayer_peer = peer
	# Added once the client's own API is in place, so it starts as a client.
	# Every peer judges and feels health by the same settings.
	var health: PlayerHealth = PlayerHealth.new()
	health.name = "PlayerHealth"
	health.settings = Combat.player_health.settings
	combat.add_child(health)
	_add_client_systems(combat)
	var peers_before: int = multiplayer.get_peers().size()
	for frame: int in CONNECT_FRAMES:
		if multiplayer.get_peers().size() > peers_before and api.get_peers().has(HOST):
			break
		await wait_process_frames(1)
	return root


## Adds whatever else a test file needs under a client copy's stand-in
## Combat before it connects, as the copies above are added. None here.
func _add_client_systems(_combat: StubCombat) -> void:
	pass


## The port the host listens on. A test file with a port of its own
## overrides this.
func _port() -> int:
	return TEST_PORT


func _client_id() -> int:
	return _client_lag.multiplayer.get_unique_id()


## A Damageable outside the tree, so the host's and the client's copies of a
## mover can share an id without both registering with this process's
## Combat.
func _loose_damageable(id: int) -> Damageable:
	var damageable: Damageable = Damageable.new()
	damageable.target_id = id
	damageable.health = damageable.max_health
	autofree(damageable)
	return damageable


## A host mover standing at `at` (canonical), turned to `yaw`.
func _host_mover(id: int, at: Vector3 = MOVER_AT, yaw: float = MOVER_YAW) -> Node3D:
	var root: Node3D = Node3D.new()
	var motion: ReplicatedMotion = ReplicatedMotion.new()
	motion.damageable = _loose_damageable(id)
	root.add_child(motion)
	add_child_autofree(root)
	root.global_position = WorldOrigin.to_local(at)
	root.global_rotation = Vector3(0.0, yaw, 0.0)
	return root


## The client's copy of mover `id`, with one hitbox.
func _replica(id: int) -> Node3D:
	var root: Node3D = Node3D.new()
	var damageable: Damageable = _loose_damageable(id)
	var hitbox: Hitbox = Hitbox.new()
	hitbox.name = "Hitbox"
	hitbox.damageable = damageable
	root.add_child(hitbox)
	var motion: ReplicatedMotion = ReplicatedMotion.new()
	motion.name = "ReplicatedMotion"
	motion.damageable = damageable
	motion.stream = _client_motion
	motion.lag_compensation = _client_lag
	root.add_child(motion)
	_client_root.add_child(root)
	return root


func _sync_client_clock() -> void:
	var now: float = NetManager.local_time()
	NetManager.clock.add_answer(now, now, now)
