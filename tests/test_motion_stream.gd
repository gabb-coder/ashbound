extends ClientCopyCase
## Snapshots of host-driven movers reaching a client copy: what they carry,
## how they are packed, and what the host sends a peer that joins late.

const MOVERS: int = 30
## The local origin moved off the canonical one, as past 512 m, m.
const SHIFTED_ORIGIN: Vector3i = Vector3i(600, 0, -600)


func test_the_client_is_connected_to_the_host() -> void:
	assert_eq(multiplayer.get_peers(), PackedInt32Array([_client_id()]))
	assert_false(_client_motion.multiplayer.is_server())
	assert_true(Combat.motion.multiplayer.is_server())


## Carried canonical: drawn where it is however far the local origin moved.
func test_snapshots_reach_the_clients_copy_of_a_mover() -> void:
	WorldOrigin.offset = SHIFTED_ORIGIN
	_host_mover(FIRST_ID)
	var replica: Node3D = _replica(FIRST_ID)
	_sync_client_clock()
	await wait_seconds(STREAM_SECONDS)
	assert_true(replica.visible)
	assert_almost_eq(WorldOrigin.to_world(replica.global_position), MOVER_AT, Vector3.ONE * 0.001)
	assert_almost_eq(replica.global_rotation.y, MOVER_YAW, 0.001)
	assert_gt(_client_motion.packets.size(), 3)


func test_many_movers_go_in_packets_of_at_most_24_under_one_stamp() -> void:
	for index: int in MOVERS:
		_host_mover(FIRST_ID + index, MOVER_AT + Vector3.RIGHT * index)
	await wait_seconds(STREAM_SECONDS)
	var per_stamp: Dictionary[float, int] = {}
	var packets_per_stamp: Dictionary[float, int] = {}
	for packet: Array in _client_motion.packets:
		var ids: PackedInt64Array = packet[1]
		assert_lte(ids.size(), Combat.motion.settings.movers_per_packet)
		per_stamp[packet[0]] = per_stamp.get(packet[0], 0) + ids.size()
		packets_per_stamp[packet[0]] = packets_per_stamp.get(packet[0], 0) + 1
	assert_gt(per_stamp.size(), 2)
	for stamp: float in per_stamp:
		assert_eq(per_stamp[stamp], MOVERS, "every mover under one stamp")
		assert_eq(packets_per_stamp[stamp], 2, "in two packets")


func test_a_snapshot_of_a_mover_the_client_does_not_have_is_passed_over() -> void:
	_host_mover(FIRST_ID + 1)
	_host_mover(FIRST_ID, MOVER_AT + Vector3.LEFT)
	var replica: Node3D = _replica(FIRST_ID)
	_sync_client_clock()
	await wait_seconds(STREAM_SECONDS)
	var ids: PackedInt64Array = _client_motion.packets[-1][1]
	assert_eq(ids, PackedInt64Array([FIRST_ID + 1, FIRST_ID]), "the unknown one comes first")
	assert_almost_eq(
		WorldOrigin.to_world(replica.global_position), MOVER_AT + Vector3.LEFT, Vector3.ONE * 0.001,
		"the known one after it is still drawn",
	)

func test_a_late_joiner_is_caught_up_only_on_targets_that_ask_for_it() -> void:
	var asks: Damageable = Damageable.new()
	var spawned: Damageable = Damageable.new()
	spawned.catch_up_on_join = false
	for target: Damageable in [asks, spawned]:
		var root: Node3D = Node3D.new()
		root.add_child(target)
		add_child_autofree(root)
	asks.set_health(40.0)
	var late: Node = await _join("ClientPeerLate")
	await wait_process_frames(10)
	var caught_up: Dictionary[int, float] = (late.get_node("Combat") as StubCombat).caught_up
	assert_eq(caught_up.get(asks.target_id), 40.0)
	assert_false(caught_up.has(spawned.target_id), "its spawn record carries its health")
	assert_eq(_client_combat.caught_up, {}, "nothing for the peer that was already there")
