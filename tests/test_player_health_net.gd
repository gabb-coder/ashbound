extends ClientCopyCase
## Player health crossing a real ENet connection inside this process: what a
## client copy (tests/support/client_copy_case.gd) learns as it joins,
## including a revive under way, the broadcasts that keep a connected client
## in step, and a client's own revive request judged by the host.

const HEALTH_PORT: int = 47801
## A roster entry with no connection, as a peer is just before it connects.
const TARGET: int = 6
const HOST_AT: Vector3 = Vector3(20.0, 0.0, 20.0)
## From the target: inside the 2.5 m reach, and outside it, m.
const NEAR: Vector3 = Vector3(1.5, 0.0, 0.0)
const FAR: Vector3 = Vector3(4.0, 0.0, 0.0)
## Long enough for a reliable message to cross loopback, process frames.
const DELIVERY_FRAMES: int = 10
const FIELDS: Array[StringName] = [
	&"condition", &"health", &"timer_ends_at", &"reviver_peer_id", &"revive_started_at",
	&"revive_ends_at",
]

var _raised: HealthSignalLog
var _sounded: PlayerHealthSettings
var _saved_settings: PlayerHealthSettings


func _port() -> int:
	return HEALTH_PORT


## Every client copy takes the host's settings as it joins.
func before_each() -> void:
	_saved_settings = Combat.player_health.settings
	_sounded = _saved_settings.duplicate()
	for sound: StringName in [&"hurt_sound", &"revive_sound"]:
		_sounded.set(sound, SoundFixtures.sound(sound))
	Combat.player_health.settings = _sounded
	await super()
	GameState.add_player(TARGET)
	GameState.set_player_position(HOST, HOST_AT)
	GameState.set_player_position(TARGET, HOST_AT + NEAR)
	_raised = HealthSignalLog.new()
	_raised.start()


func after_each() -> void:
	_raised.stop()
	GameState.remove_player(TARGET)
	for peer_id: int in [HOST, TARGET, _client_id()]:
		GameState.clear_player_position(peer_id)
	Combat.player_health.settings = _saved_settings
	super()


func _health_of(client_root: Node) -> PlayerHealth:
	return client_root.get_node("Combat/PlayerHealth")


## Down the target and have the host's own player start reviving them.
func _revive_under_way() -> PlayerVitals:
	assert_true(Combat.player_health.damage(TARGET, 100.0, HOST_AT, &"test"))
	Combat.player_health.request_revive(TARGET, true)
	var target: PlayerVitals = Combat.player_health.get_vitals(TARGET)
	assert_eq(target.reviver_peer_id, HOST)
	return target


func _assert_same_entries(copy: PlayerHealth) -> void:
	var host_ids: Array[int] = Combat.player_health._roster.get_peer_ids()
	assert_eq(copy._roster.get_peer_ids(), host_ids)
	for peer_id: int in host_ids:
		var host_entry: PlayerVitals = Combat.player_health.get_vitals(peer_id)
		var copy_entry: PlayerVitals = copy.get_vitals(peer_id)
		for field: StringName in FIELDS:
			assert_eq(copy_entry.get(field), host_entry.get(field), "%d %s" % [peer_id, field])


func test_a_late_joiner_learns_every_entry_including_a_revive_under_way() -> void:
	var fallen: int = _client_id()
	assert_true(Combat.player_health.damage(fallen, 100.0, HOST_AT, &"test"))
	Combat.player_health.advance(Combat.player_health.get_vitals(fallen).timer_ends_at)
	assert_eq(Combat.player_health.get_condition(fallen), PlayerCondition.Kind.DEAD)
	var target: PlayerVitals = _revive_under_way()
	await wait_process_frames(DELIVERY_FRAMES)
	_raised.clear()
	var late: Node = await _join("ClientPeerLate")
	await wait_process_frames(DELIVERY_FRAMES)
	var late_id: int = late.get_node("Combat/Motion").multiplayer.get_unique_id()
	var everyone: Array[int] = [HOST, TARGET, fallen, late_id]
	everyone.sort()
	assert_eq(Combat.player_health._roster.get_peer_ids(), everyone)
	_assert_same_entries(_health_of(late))
	assert_eq(
		_raised.of(&"revive_progress_changed"),
		[[TARGET, HOST, target.revive_started_at, target.revive_ends_at]],
		"raised by the late joiner, once",
	)
	for happening: StringName in [&"player_downed", &"player_died", &"noise_made"]:
		assert_eq(_raised.of(happening), [], "%s: learnt, not happening" % happening)


func test_broadcasts_keep_a_connected_client_in_step() -> void:
	_revive_under_way()
	await wait_process_frames(DELIVERY_FRAMES)
	_assert_same_entries(_health_of(_client_root))
	assert_eq(_raised.of(&"player_downed"), [[TARGET], [TARGET]], "on the host and the client")


func test_a_clients_revive_request_is_judged_by_the_host() -> void:
	assert_true(Combat.player_health.damage(TARGET, 100.0, HOST_AT, &"test"))
	var client: PlayerHealth = _health_of(_client_root)
	GameState.set_player_position(_client_id(), HOST_AT + NEAR + FAR)
	client.request_revive(TARGET, true)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_false(Combat.player_health.get_vitals(TARGET).is_being_revived(), "4 m away")
	GameState.set_player_position(_client_id(), HOST_AT)
	client.request_revive(TARGET, true)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(Combat.player_health.get_vitals(TARGET).reviver_peer_id, _client_id())
	assert_eq(client.get_vitals(TARGET).reviver_peer_id, _client_id(), "told back")
	client.request_revive(TARGET, false)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_false(Combat.player_health.get_vitals(TARGET).is_being_revived())
	assert_false(client.get_vitals(TARGET).is_being_revived())


func test_a_client_copy_never_runs_the_hosts_rules() -> void:
	var client: PlayerHealth = _health_of(_client_root)
	assert_true(Combat.player_health.damage(TARGET, 100.0, HOST_AT, &"test"))
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(client.get_condition(TARGET), PlayerCondition.Kind.DOWNED)
	client.advance(client.get_vitals(TARGET).timer_ends_at + 60.0)
	assert_eq(client.get_condition(TARGET), PlayerCondition.Kind.DOWNED, "only the host's timers")
	assert_false(client.damage(_client_id(), 50.0, HOST_AT, &"test"))
	assert_eq(client.get_health(_client_id()), 100.0)
	assert_eq(client.get_multiplayer_authority(), HOST)
	assert_false(client.is_multiplayer_authority())


## The story's care for the crew (PlayerCare) goes by the same broadcasts.
func test_a_client_hears_of_a_dressed_wound_and_of_being_brought_along() -> void:
	var client: PlayerHealth = _health_of(_client_root)
	var friend: int = _client_id()
	assert_true(Combat.player_health.damage(friend, 80.0, HOST_AT, &"test"))
	_revive_under_way()
	await wait_process_frames(DELIVERY_FRAMES)
	assert_false(client.heal(friend, 60.0), "only the host heals")
	client.bring(friend, HOST_AT)
	assert_eq(client.get_health(friend), 20.0, "and only the host moves anyone")
	assert_true(Combat.player_health.heal(friend, 60.0))
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(client.get_health(friend), 80.0)
	_raised.clear()
	Combat.player_health.bring(TARGET, HOST_AT + FAR)
	await wait_process_frames(DELIVERY_FRAMES)
	_assert_same_entries(client)
	assert_eq(client.get_condition(TARGET), PlayerCondition.Kind.ALIVE)
	assert_eq(_raised.of(&"player_respawned").size(), 2, "on the host and the client")
