extends HealthCase
## Player health on the host (this peer, offline): damage, what each change
## raises and in what order, the bleed-out, death and respawn timers, and
## the wipe and solo rules. Revives are in test_player_revive.gd; what
## crosses a connection is in test_player_health_net.gd.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWNER_SCRIPT: GDScript = preload("res://src/net/player_spawner.gd")
const TEST_PORT: int = 47801
const TEAMMATE: int = 5
const OTHER: int = 6
const SOURCE: Vector3 = Vector3(10.0, 1.0, -9.0)
const KIND: StringName = &"bite"


func test_offline_there_is_one_entry_for_the_local_player() -> void:
	var vitals: PlayerVitals = health.get_vitals(NetManager.local_player_id())
	assert_eq(NetManager.local_player_id(), LOCAL)
	assert_not_null(vitals)
	assert_eq(vitals.condition, ALIVE)
	assert_eq(vitals.health, 100.0)
	assert_null(health.get_vitals(TEAMMATE))
	assert_eq(health.get_condition(TEAMMATE), ALIVE, "no entry reads as up")
	assert_eq(health.get_parent(), Combat)
	assert_eq(health.get_path(), NodePath("/root/Combat/PlayerHealth"))


func test_a_hit_raises_its_sound_then_health_then_hurt() -> void:
	assert_true(health.damage(LOCAL, 30.0, SOURCE, KIND))
	assert_eq(raised.entries, [
		[&"noise_made", hurt_sound, LOCAL_AT, 0.75, LOCAL],
		[&"player_health_changed", LOCAL, 70.0, 100.0],
		[&"player_hurt", LOCAL, 30.0, SOURCE, KIND],
	])
	assert_eq(health.get_health(LOCAL), 70.0)


## The fall is heard from the body's foley as it meets the ground, not here
## (test_downed_foley.gd).
func test_the_blow_that_downs_adds_the_condition_and_downed() -> void:
	add_teammate(TEAMMATE)
	raised.clear()
	assert_true(health.damage(LOCAL, 120.0, SOURCE, KIND))
	var ends_at: float = health.get_vitals(LOCAL).timer_ends_at
	assert_eq(raised.entries, [
		[&"noise_made", hurt_sound, LOCAL_AT, 1.0, LOCAL],
		[&"player_health_changed", LOCAL, 0.0, 100.0],
		[&"player_hurt", LOCAL, 120.0, SOURCE, KIND],
		[&"player_condition_changed", LOCAL, DOWNED, ends_at],
		[&"player_downed", LOCAL],
	])
	assert_almost_eq(ends_at - now(), 30.0, CLOCK_SLACK, "a teammate is still up")


func test_a_hit_with_no_sound_sets_still_lands_in_silence() -> void:
	var silent: PlayerHealthSettings = health.settings.duplicate()
	silent.hurt_sound = null
	health.settings = silent
	assert_true(health.damage(LOCAL, 120.0, SOURCE, KIND))
	assert_eq(health.get_condition(LOCAL), DOWNED)
	assert_eq(raised.of(&"noise_made"), [], "reported once, never a stand-in")
	assert_eq(raised.of(&"player_downed"), [[LOCAL]])


func test_players_are_never_damageables() -> void:
	health.damage(LOCAL, 60.0, SOURCE, KIND)
	put_down(LOCAL)
	health.advance(health.get_vitals(LOCAL).timer_ends_at)
	assert_eq(raised.of(&"damage_dealt"), [])
	assert_eq(raised.of(&"enemy_killed"), [])
	assert_null(Combat.get_target(LOCAL))


func test_alone_the_bleed_out_is_8_seconds_and_a_wipe_cuts_the_rest() -> void:
	add_teammate(TEAMMATE)
	var teammate_ends_at: float = put_down(TEAMMATE)
	assert_almost_eq(teammate_ends_at - now(), 30.0, CLOCK_SLACK, "the local player is up")
	raised.clear()
	var local_ends_at: float = put_down(LOCAL)
	assert_almost_eq(local_ends_at - now(), 8.0, CLOCK_SLACK, "nobody else is up")
	assert_eq(health.get_vitals(TEAMMATE).timer_ends_at, local_ends_at, "cut by the wipe")
	assert_eq(raised.names().back(), &"player_health_changed")
	assert_has(raised.of(&"player_condition_changed"), [TEAMMATE, DOWNED, local_ends_at])


func test_hits_on_the_downed_dead_and_protected_are_ignored() -> void:
	var ends_at: float = put_down(LOCAL)
	raised.clear()
	assert_false(health.damage(LOCAL, 10.0, SOURCE, KIND), "downed")
	health.advance(ends_at)
	assert_false(health.damage(LOCAL, 10.0, SOURCE, KIND), "dead")
	health.advance(health.get_vitals(LOCAL).timer_ends_at)
	assert_true(health.is_protected(LOCAL), "just respawned")
	assert_false(health.damage(LOCAL, 10.0, SOURCE, KIND), "protected")
	assert_eq(raised.of(&"player_hurt"), [])


func test_bleeding_out_kills_and_the_dead_respawn_on_their_slot() -> void:
	add_teammate(OTHER)
	add_teammate(TEAMMATE)
	var ends_at: float = put_down(OTHER)
	raised.clear()
	health.advance(ends_at - 0.1)
	assert_eq(raised.entries, [], "not yet")
	health.advance(ends_at)
	var respawn_at: float = ends_at + 8.0
	assert_eq(raised.entries, [
		[&"player_condition_changed", OTHER, DEAD, respawn_at],
		[&"player_died", OTHER],
		[&"player_health_changed", OTHER, 0.0, 100.0],
	])
	raised.clear()
	health.advance(respawn_at)
	var slot: Vector3 = Vector3(2.0, 0.0, 0.0)
	assert_eq(raised.entries, [
		[&"player_respawned", OTHER, slot],
		[&"player_condition_changed", OTHER, ALIVE, respawn_at + 1.5],
		[&"player_health_changed", OTHER, 100.0, 100.0],
	], "second in the sorted roster [5, 6]")
	assert_eq(health.get_health(OTHER), 100.0)


func test_damage_does_nothing_off_the_host() -> void:
	health.damage(LOCAL, 30.0, SOURCE, KIND)
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), OK)
	assert_false(NetManager.is_host(), "connecting")
	raised.clear()
	assert_false(health.damage(LOCAL, 50.0, SOURCE, KIND))
	assert_eq(health.get_health(LOCAL), 70.0)
	assert_eq(raised.entries, [])


func test_timers_do_nothing_off_the_host() -> void:
	var ends_at: float = put_down(LOCAL)
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), OK)
	raised.clear()
	health.advance(ends_at + 60.0)
	assert_eq(health.get_condition(LOCAL), DOWNED)
	assert_eq(raised.entries, [])


## The spawner hands each player's node to its own peer; the health of all
## of them stays with the host.
func test_health_stays_under_the_hosts_authority_when_players_spawn() -> void:
	var spawner: PlayerSpawner = SPAWNER_SCRIPT.new()
	spawner.player_scene = PLAYER_SCENE
	add_child_autofree(spawner)
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	add_teammate(TEAMMATE)
	await wait_process_frames(2)
	assert_eq(spawner.get_player(TEAMMATE).get_multiplayer_authority(), TEAMMATE)
	assert_eq(health.get_multiplayer_authority(), NetManager.HOST_PEER_ID)
	assert_true(health.is_multiplayer_authority())


## Roster entries can exist before (or after) the peer's connection does;
## the host makes their entry and sends them nothing.
func test_a_peer_with_no_connection_gets_an_entry_and_no_catch_up() -> void:
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	var sent: RpcLog = RpcLog.new(get_tree().get_multiplayer())
	get_tree().set_multiplayer(sent, health.get_path())
	add_teammate(TEAMMATE)
	get_tree().set_multiplayer(null, health.get_path())
	assert_eq(sent.to_peer(TEAMMATE), [], "nothing is sent to a peer with no connection")
	assert_has(sent.to_peer(0), &"_set_player_condition", "every peer learns of its entry")
	assert_false(multiplayer.get_peers().has(TEAMMATE))
	assert_eq(health.get_vitals(TEAMMATE).condition, ALIVE)
	assert_eq(health.get_vitals(TEAMMATE).health, 100.0)
	assert_has(raised.of(&"player_condition_changed"), [TEAMMATE, ALIVE, 0.0])


## A joiner is caught up on targets (Combat) before players (PlayerHealth),
## and a leaver forgotten in the same order.
func test_combat_hears_of_joins_and_leaves_before_player_health() -> void:
	for joined_or_left: Signal in [EventBus.player_joined, EventBus.player_left]:
		var heard: Array[Object] = []
		for connection: Dictionary in joined_or_left.get_connections():
			var listener: Object = (connection["callable"] as Callable).get_object()
			if listener == Combat or listener == health:
				heard.append(listener)
		assert_eq(heard, [Combat, health], joined_or_left.get_name())


func test_leaving_drops_the_entry_and_a_session_resets_them() -> void:
	add_teammate(TEAMMATE)
	put_down(LOCAL)
	GameState.remove_player(TEAMMATE)
	assert_null(health.get_vitals(TEAMMATE))
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	assert_eq(health.get_condition(LOCAL), ALIVE, "hosting starts everyone afresh")
	NetManager.leave_game()
	assert_eq(health.get_condition(LOCAL), ALIVE)
	assert_not_null(health.get_vitals(NetManager.local_player_id()))


## Hands every RPC of the nodes under it to the session's own multiplayer
## API, noting the peer and method of each.
class RpcLog:
	extends MultiplayerAPIExtension
	var _base: MultiplayerAPI
	var _sent: Array[Array] = []

	func _init(base: MultiplayerAPI) -> void:
		_base = base

	## Methods sent to `peer`, 0 for every peer, in the order sent.
	func to_peer(peer: int) -> Array[StringName]:
		var methods: Array[StringName] = []
		for entry: Array in _sent:
			if entry[0] == peer:
				methods.append(entry[1])
		return methods

	func _rpc(peer: int, object: Object, method: StringName, arguments: Array) -> Error:
		_sent.append([peer, method])
		return _base.rpc(peer, object, method, arguments)

	# The session's own API is polled by the tree, and keeps its own root.
	func _poll() -> Error:
		return OK

	func _object_configuration_add(object: Object, configuration: Variant) -> Error:
		return OK if object == null else _base.object_configuration_add(object, configuration)

	func _object_configuration_remove(object: Object, configuration: Variant) -> Error:
		return OK if object == null else _base.object_configuration_remove(object, configuration)

	func _set_multiplayer_peer(peer: MultiplayerPeer) -> void:
		_base.multiplayer_peer = peer

	func _get_multiplayer_peer() -> MultiplayerPeer:
		return _base.multiplayer_peer

	func _get_unique_id() -> int:
		return _base.get_unique_id()

	func _get_peer_ids() -> PackedInt32Array:
		return _base.get_peers()

	func _get_remote_sender_id() -> int:
		return _base.get_remote_sender_id()
