extends EnemySyncCase
## EnemySync across a real ENet connection: what the host tells a client
## about its monsters (read where the client holds it), and how the client
## makes, keeps and frees its copies. How a copy is drawn, posed and kept in
## step is in test_enemy_copies.gd.

const ENEMY_PORT: int = 47800
const SOLO_ID: int = COPY_ID + 1
const UNKNOWN_ID: int = COPY_ID + 2
const FAKE_PEER: int = 777777
const HUNT_PARAM: Vector3 = Vector3(2.0, 0.0, -3.0)
const HUNT_AUX: int = 1
## Damage taken before a late joiner comes, hp.
const WOUND: float = 30.0
const KILLING_BLOW: float = 1000.0
## Where a second monster stands from the first, m: bodies apart.
const APART: Vector3 = Vector3(3.0, 0.0, 0.0)


func _port() -> int:
	return ENEMY_PORT


func _held_states(held: HeldSpawn) -> Array[MonsterStateQueue.Entry]:
	return held.states.take_due(INF)


func test_enemies_runs_last_under_combat_with_host_only_reliable_rpcs() -> void:
	assert_eq(Combat.get_child(-1), Combat.enemies, "after every other Combat part")
	assert_eq(String(Combat.enemies.name), "Enemies")
	var config: Dictionary = (Combat.enemies.get_script() as Script).get_rpc_config()
	for method: StringName in [&"_spawn", &"_despawn", &"_set_state"]:
		var mode: Dictionary = config[method]
		assert_eq(mode["rpc_mode"], MultiplayerAPI.RPC_MODE_AUTHORITY, "%s from the host" % method)
		assert_eq(mode["transfer_mode"], MultiplayerPeer.TRANSFER_MODE_RELIABLE, "%s" % method)
		assert_false(mode["call_local"], "%s goes to the others" % method)
	assert_eq(MonsterKinds.scene_of(ASHMAW).resource_path, "res://src/enemies/monster.tscn")


func test_a_spawn_reaches_the_client_with_its_kind_place_health_and_states() -> void:
	watch_signals(EventBus)
	var monster: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	var id: int = monster.get_target_id()
	assert_gt(id, EnemySync.ID_BASE, "clear of scene target ids")
	assert_signal_emitted_with_parameters(EventBus, "enemy_spawned", [id, ASHMAW, MOVER_AT])
	var spawned_at: float = monster.state_started_at
	monster.set_state(MonsterStateId.Id.HUNT, HUNT_PARAM, HUNT_AUX)
	var both: Callable = func() -> bool:
		return _client_sync._held.has(id) and _client_sync._held[id].states.size() == 2
	assert_true(await _until(both), "held where the client has no container")
	var held: HeldSpawn = _client_sync._held[id]
	assert_eq(held.kind, ASHMAW)
	assert_eq(held.den_index, DEN)
	assert_almost_eq(held.world_position, MOVER_AT, Vector3.ONE * EXACT)
	assert_almost_eq(held.yaw, MOVER_YAW, EXACT)
	assert_eq(held.health, monster.archetype.max_health)
	var states: Array[MonsterStateQueue.Entry] = _held_states(held)
	assert_eq(states[0].state, MonsterStateId.Id.ROAM, "the state it was made in")
	assert_eq(states[0].started_at, spawned_at)
	assert_eq(states[1].state, MonsterStateId.Id.HUNT)
	assert_eq(states[1].started_at, monster.state_started_at)
	assert_eq(states[1].param, HUNT_PARAM)
	assert_eq(states[1].aux, HUNT_AUX)
	assert_null(_client_sync.get_monster(id), "no copy without a container")


func test_a_late_joiner_is_sent_every_monster_as_it_is_now() -> void:
	var hunter: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	var corpse: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT + Vector3.RIGHT * 3.0, 0.0)
	Combat.damage_target(hunter.get_target_id(), WOUND, &"body", HOST)
	hunter.set_state(MonsterStateId.Id.HUNT, HUNT_PARAM, HUNT_AUX)
	Combat.damage_target(corpse.get_target_id(), KILLING_BLOW, &"body", HOST)
	var late: Node = await _join("ClientPeer2")
	var late_sync: EnemySync = late.get_node("Combat/Enemies")
	assert_true(await _until(func() -> bool: return late_sync._held.size() == 2), "both sent")
	var hunter_copy: HeldSpawn = late_sync._held[hunter.get_target_id()]
	assert_eq(hunter_copy.health, hunter.damageable.health, "its health now")
	var hunting: Array[MonsterStateQueue.Entry] = _held_states(hunter_copy)
	assert_eq(hunting.size(), 1, "only the state it is in")
	assert_eq(hunting[0].state, MonsterStateId.Id.HUNT)
	assert_eq(hunting[0].started_at, hunter.state_started_at)
	assert_eq(hunting[0].param, HUNT_PARAM)
	assert_eq(hunting[0].aux, HUNT_AUX)
	var corpse_copy: HeldSpawn = late_sync._held[corpse.get_target_id()]
	assert_eq(corpse_copy.health, 0.0, "a corpse too")
	assert_eq(_held_states(corpse_copy)[0].state, MonsterStateId.Id.DEAD)
	var late_id: int = late.multiplayer.get_unique_id()
	assert_eq(Combat.enemies.catch_up_peer(late_id), 2, "a connected peer gets them all")
	assert_eq(Combat.enemies.catch_up_peer(HOST), 0, "never this peer itself")
	assert_eq(Combat.enemies.catch_up_peer(FAKE_PEER), 0, "nor a peer with no connection")
	assert_eq(_client_sync.catch_up_peer(late_id), 0, "nor from a client")


func test_a_listed_peer_with_no_connection_is_sent_nothing_and_forgotten_when_it_goes() -> void:
	Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	watch_signals(Combat.enemies)
	assert_true(GameState.add_player(FAKE_PEER), "a joiner the roster names first")
	assert_true(GameState.remove_player(FAKE_PEER))
	assert_signal_emitted_with_parameters(Combat.enemies, "peer_forgotten", [FAKE_PEER])


func test_a_spawn_of_an_id_already_here_is_passed_over() -> void:
	_register_client_packs()
	watch_signals(EventBus)
	_send_copy(COPY_ID, 180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	_send_copy(COPY_ID, 50.0, MonsterStateId.Id.HUNT, NetManager.session_time())
	_send_copy(SOLO_ID, 120.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync.get_monster(SOLO_ID) != null))
	assert_eq(_client_sync.get_monsters().size(), 2)
	var copy: Monster = _client_sync.get_monster(COPY_ID)
	assert_true(copy.is_replica)
	assert_eq(copy.get_parent(), _client_packs)
	assert_eq(copy.damageable.health, 180.0, "the first spawn stands")
	assert_eq(copy.kind, ASHMAW)
	assert_eq(copy.den_index, DEN)
	assert_eq(get_signal_emit_count(EventBus, "enemy_spawned"), 2, "once per monster")


func test_states_and_despawns_for_unknown_ids_are_passed_over() -> void:
	_register_client_packs()
	_send_copy(COPY_ID, 180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null))
	watch_signals(EventBus)
	var hunt: int = MonsterStateId.Id.HUNT
	Combat.enemies._set_state.rpc_id(_client_id(), UNKNOWN_ID, hunt, 0.0, Vector3.ZERO, 0)
	Combat.enemies._despawn.rpc_id(_client_id(), UNKNOWN_ID)
	Combat.enemies._despawn.rpc_id(_client_id(), COPY_ID)
	assert_true(await _until(func() -> bool: return _client_sync.get_monsters().is_empty()))
	assert_signal_emit_count(EventBus, "enemy_despawned", 1, "only the one that was here")
	assert_signal_emitted_with_parameters(EventBus, "enemy_despawned", [COPY_ID])
	assert_eq(_client_sync._held.size(), 0, "nothing made up for the unknown id")


func test_spawns_wait_for_a_container_then_are_made_there_with_their_states() -> void:
	var start: float = NetManager.session_time() - 1.0
	_send_copy(COPY_ID, 150.0, MonsterStateId.Id.ROAM, start)
	var hunt: int = MonsterStateId.Id.HUNT
	Combat.enemies._set_state.rpc_id(_client_id(), COPY_ID, hunt, start + 0.5, HUNT_PARAM, HUNT_AUX)
	_send_copy(SOLO_ID, 180.0, MonsterStateId.Id.ROAM, start)
	Combat.enemies._despawn.rpc_id(_client_id(), SOLO_ID)
	var waiting: Callable = func() -> bool:
		return _client_sync._held.has(COPY_ID) and _client_sync._held[COPY_ID].states.size() == 2
	assert_true(await _until(waiting))
	await _until(func() -> bool: return not _client_sync._held.has(SOLO_ID))
	assert_false(_client_sync._held.has(SOLO_ID), "a held spawn can be taken away")
	watch_signals(EventBus)
	_register_client_packs()
	var copy: Monster = _client_sync.get_monster(COPY_ID)
	assert_not_null(copy, "made once there is somewhere to put it")
	assert_eq(copy.get_parent(), _client_packs)
	assert_eq(copy.damageable.health, 150.0)
	assert_eq(copy._replica.waiting_count(), 2, "its states wait for the view")
	assert_eq(_client_sync._held.size(), 0)
	assert_signal_emitted_with_parameters(EventBus, "enemy_spawned", [COPY_ID, ASHMAW, MOVER_AT])


func test_a_client_session_starting_frees_its_solo_monsters_and_stale_holds() -> void:
	_register_client_packs()
	var solo: Monster = MonsterKinds.scene_of(ASHMAW).instantiate()
	solo.prepare(SOLO_ID, ASHMAW, DEN, false, _client_sync)
	_client_sync._roster.add(solo, MOVER_AT, MOVER_YAW)
	_send_copy(COPY_ID, 180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null))
	watch_signals(EventBus)
	EventBus.session_started.emit()
	assert_null(_client_sync.get_monster(SOLO_ID), "a solo monster gives way")
	assert_true(solo.is_queued_for_deletion())
	assert_null(Combat.get_target(SOLO_ID), "its id is free for a monster of the host's")
	assert_signal_emitted_with_parameters(EventBus, "enemy_despawned", [SOLO_ID])
	assert_not_null(_client_sync.get_monster(COPY_ID), "the host's copies stay")
	await wait_process_frames(2)
	assert_false(is_instance_valid(solo), "freed")


func test_a_session_starting_or_ending_leaves_the_host_its_monsters() -> void:
	var monster: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	var id: int = monster.get_target_id()
	assert_true(await _until(func() -> bool: return _client_sync._held.has(id)))
	EventBus.session_started.emit()
	assert_eq(Combat.enemies.get_monster(id), monster, "the host keeps its own")
	assert_false(_client_sync._held.has(id), "held from before the session: stale")
	EventBus.session_ended.emit(&"test")
	assert_eq(Combat.enemies.get_monster(id), monster, "and keeps it once alone")
	assert_false(monster.is_queued_for_deletion())


func test_a_session_ending_frees_every_copy() -> void:
	_register_client_packs()
	_send_copy(COPY_ID, 180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	_send_copy(SOLO_ID, 0.0, MonsterStateId.Id.DEAD, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync.get_monsters().size() == 2))
	var copies: Array[Monster] = _client_sync.get_monsters()
	watch_signals(EventBus)
	EventBus.session_ended.emit(&"test")
	assert_eq(_client_sync.get_monsters().size(), 0)
	for copy: Monster in copies:
		assert_true(copy.is_queued_for_deletion())
	assert_signal_emit_count(EventBus, "enemy_despawned", 2, "each one said")


func test_a_despawn_on_the_host_reaches_the_client() -> void:
	var monster: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	var id: int = monster.get_target_id()
	assert_true(await _until(func() -> bool: return _client_sync._held.has(id)), "sent")
	Combat.enemies.despawn(monster)
	assert_null(Combat.enemies.get_monster(id), "gone here")
	assert_true(await _until(func() -> bool: return not _client_sync._held.has(id)), "and there")


func test_the_hosts_container_leaving_takes_its_monsters_away_on_every_peer() -> void:
	Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT + APART, 0.0)
	assert_true(await _until(func() -> bool: return _client_sync._held.size() == 2), "sent")
	remove_child(_host_packs)
	assert_eq(Combat.enemies.get_monsters().size(), 0, "gone here")
	assert_true(await _until(func() -> bool: return _client_sync._held.is_empty()), "and there")


## Damage the host deals while the client only holds the spawn is kept with
## it, so the copy is made as the monster is now: wounded, or a corpse.
func test_a_held_spawn_takes_the_damage_dealt_while_it_waits() -> void:
	var hurt: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	var killed: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT + APART, 0.0)
	assert_true(await _until(func() -> bool: return _client_sync._held.size() == 2), "held")
	Combat.damage_target(hurt.get_target_id(), WOUND, &"body", HOST)
	Combat.damage_target(killed.get_target_id(), KILLING_BLOW, &"body", HOST)
	var corpse: HeldSpawn = _client_sync._held[killed.get_target_id()]
	assert_true(await _until(func() -> bool: return corpse.health == 0.0), "the kill")
	assert_eq(_client_sync._held[hurt.get_target_id()].health, hurt.damageable.health, "the wound")


## Combat hands a damage result for a target it has no Damageable of to
## EnemySync, for the spawn it may hold.
func test_combat_gives_a_held_spawn_the_damage_result_meant_for_it() -> void:
	var full: float = MonsterFixtures.ashmaw().max_health
	var held: HeldSpawn = HeldSpawn.new(ASHMAW, DEN, MOVER_AT, MOVER_YAW, full)
	Combat.enemies._held[COPY_ID] = held
	Combat._take_damage_result(COPY_ID, WOUND, &"body", HOST, full - WOUND, Vector3.ZERO)
	Combat.enemies._held.erase(COPY_ID)
	assert_eq(held.health, full - WOUND)
