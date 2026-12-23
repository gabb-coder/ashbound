extends ClientCopyCase
## The host refusing what a client's peer reports of its player and sending
## that player back, over a real connection: MovementWatch, PlayerStateSync
## and the client's own Player.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWNER_NAME: StringName = &"PlayerSpawner"
const FAR_AWAY: Vector3 = Vector3(60.0, 0.0, 0.0)
const NEVER: Vector3 = Vector3(500.0, 0.0, 0.0)
## Long enough for the host's word to cross this process, physics ticks.
const TICKS: int = 60

var _spawner: PlayerSpawner
var _client_spawner: ClientSpawner
var _peer: int


## The client's end: only its own player and what carries the host's word.
class ClientSpawner:
	extends PlayerSpawner
	var own: Player

	func _ready() -> void:
		_state_sync = PlayerStateSync.new()
		_state_sync.name = STATE_SYNC_NAME
		_state_sync.players = self
		_state_sync.set_physics_process(false)
		add_child(_state_sync)
		_state_sync.set_physics_process(false)

	func get_local_player() -> Player:
		return own

	func _place_on_assigned_spawn_point() -> void:
		if own != null and _assigned_spawn_point != null:
			own.place(_assigned_spawn_point)


func before_each() -> void:
	_spawner = PlayerSpawner.new()
	_spawner.name = SPAWNER_NAME
	_spawner.player_scene = PLAYER_SCENE
	get_tree().root.add_child(_spawner)
	await super()
	_peer = _client_id()
	_client_spawner.own = PLAYER_SCENE.instantiate()
	_client_spawner.own.set_multiplayer_authority(_peer)
	_client_spawner.add_child(_client_spawner.own)
	_client_spawner.own.set_physics_process(false)
	await wait_process_frames(5)
	watch_signals(EventBus)


func after_each() -> void:
	_spawner.free()
	super()


func _add_client_systems(combat: StubCombat) -> void:
	_client_spawner = ClientSpawner.new()
	_client_spawner.name = SPAWNER_NAME
	combat.get_parent().add_child(_client_spawner)


func _port() -> int:
	return TEST_PORT + 3


func _report(at: Vector3, stance: PlayerStance.Kind = PlayerStance.Kind.STAND) -> void:
	await wait_physics_frames(3)
	_spawner.get_state_sync().apply_player_state(
		_peer, NetManager.session_time(), at, 0.0, 0.0,
		PlayerStateFlags.pack(stance, true, false, false),
	)


func _own_place() -> Vector3:
	return _client_spawner.own.get_world_position()


func test_a_joining_player_is_expected_at_its_spawn_point() -> void:
	var spawn: Vector3 = Vector3(_spawner.get_spawn_slot(_peer) * _spawner.spawn_spacing, 0.0, 0.0)
	assert_eq(GameState.get_player_position(_peer), spawn)
	await _report(NEVER)
	assert_eq(GameState.get_player_position(_peer), spawn)
	assert_signal_not_emitted(EventBus, "movement_refused")


func test_a_leap_changes_nothing_here_and_the_player_is_put_back() -> void:
	var start: Vector3 = GameState.get_player_position(_peer) + Vector3.FORWARD
	await _report(start)
	_client_spawner.own.place(FAR_AWAY)
	GameState.set_player_position(_peer, start)
	await _report(FAR_AWAY)
	assert_signal_emitted_with_parameters(
		EventBus, "movement_refused", [_peer, MovementJudge.Verdict.TELEPORT]
	)
	var trail: PlayerTrails = Combat.lag_compensation.trails
	assert_eq(trail.sample(_peer, NetManager.session_time())[PlayerTrails.FEET], start)
	for _tick: int in TICKS:
		if _own_place().distance_to(start) < 0.1:
			break
		await wait_physics_frames(1)
	assert_almost_eq(_own_place(), start, Vector3.ONE * 0.1)
	await _report(start)
	await _report(start + Vector3.RIGHT * 0.2)
	assert_eq(GameState.get_player_position(_peer), start + Vector3.RIGHT * 0.2, "believed again")
	assert_signal_emit_count(EventBus, "movement_refused", 1)


func test_a_respawned_player_is_there_at_once() -> void:
	await _report(GameState.get_player_position(_peer))
	EventBus.player_respawned.emit(_peer, FAR_AWAY)
	assert_eq(GameState.get_player_position(_peer), FAR_AWAY)
	await _report(Vector3.ZERO, PlayerStance.Kind.DOWNED)
	assert_eq(GameState.get_player_position(_peer), FAR_AWAY, "not back where it died")
	await _report(FAR_AWAY)
	await _report(FAR_AWAY + Vector3.RIGHT * 0.2)
	assert_eq(GameState.get_player_position(_peer), FAR_AWAY + Vector3.RIGHT * 0.2)
	assert_signal_not_emitted(EventBus, "movement_refused")


func test_a_player_is_held_to_a_walk_while_the_story_gives_it_a_lid() -> void:
	await _report(GameState.get_player_position(_peer))
	var gave: HostWord = _spawner.get_state_sync()._watch._watched[_peer].judge._gave_lid
	assert_false(gave.is_out())
	Story._messages.live.take_carry(&"lid.a", _peer, Vector3.ZERO, 0.0)
	assert_true(gave.is_out())
	Story._messages.live.take_carry(&"lid.b", HOST, Vector3.ZERO, 0.0)
	assert_true(gave.is_out(), "that one was not theirs")
	Story._messages.live.take_carry(&"lid.a", 0, Vector3.ZERO, 0.0)
	assert_false(gave.is_out())
	Story._messages.live.forget()


func test_the_hosts_own_player_is_not_judged() -> void:
	EventBus.player_respawned.emit(HOST, FAR_AWAY)
	EventBus.player_condition_changed.emit(HOST, PlayerCondition.Kind.DOWNED, 0.0)
	assert_false(_spawner.get_state_sync()._watch._watched.has(HOST))


func test_whoever_leaves_is_forgotten() -> void:
	await _report(GameState.get_player_position(_peer))
	var watch: MovementWatch = _spawner.get_state_sync()._watch
	assert_true(watch._watched.has(_peer))
	_client_spawner.own.free()
	_client_root.multiplayer.multiplayer_peer.close()
	GameState.remove_player(_peer)
	assert_false(watch._watched.has(_peer))
