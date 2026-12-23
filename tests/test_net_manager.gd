extends GutTest
## Single-process checks. Host/client/late-join behaviour across processes is
## covered by tests/manual/net_smoke.sh.

const TEST_PORT: int = 47777
const TEST_ADDRESS: String = "127.0.0.1"
const SHORT_TIMEOUT: float = 0.2
const LONG_TIMEOUT: float = 30.0
const TIMEOUT_MARGIN: float = 0.3
## A conditioned link's delay, and long enough to be sure it has passed, s.
const LINK_DELAY: float = 0.05
const PAST_LINK_DELAY: float = 0.25
## A peer other than this one, as a delivery's sender.
const OTHER_PEER: int = 5

var _default_timeout: float


func before_each() -> void:
	_default_timeout = NetManager.connect_timeout_seconds


func after_each() -> void:
	NetManager.leave_game()
	NetManager.links.configure(0.0, 0.0, 0.0, 0)
	NetManager.connect_timeout_seconds = _default_timeout
	GameState.world_kind = GameState.WorldKind.FREE


func test_starts_offline_with_host_authority() -> void:
	assert_false(NetManager.is_online())
	assert_true(NetManager.is_host())


func test_host_game_starts_session() -> void:
	watch_signals(EventBus)
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	assert_true(NetManager.is_online())
	assert_true(NetManager.is_host())
	assert_eq(GameState.get_player_ids(), [NetManager.HOST_PEER_ID])
	assert_ne(GameState.world_seed, 0)
	assert_signal_emitted(EventBus, "session_started")


func test_host_game_twice_is_rejected() -> void:
	NetManager.host_game(TEST_PORT)
	var world_seed: int = GameState.world_seed
	assert_eq(NetManager.host_game(TEST_PORT), ERR_ALREADY_IN_USE)
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), ERR_ALREADY_IN_USE)
	assert_eq(GameState.world_seed, world_seed)


func test_leave_game_clears_session() -> void:
	NetManager.host_game(TEST_PORT)
	watch_signals(EventBus)
	NetManager.leave_game()
	assert_false(NetManager.is_online())
	assert_eq(GameState.player_count(), 0)
	assert_eq(GameState.world_seed, 0)
	assert_signal_emitted_with_parameters(EventBus, "session_ended", [NetManager.END_LEFT])


func test_leave_game_when_offline_does_nothing() -> void:
	watch_signals(EventBus)
	NetManager.leave_game()
	assert_signal_not_emitted(EventBus, "session_ended")


func test_port_is_free_again_after_leaving() -> void:
	NetManager.host_game(TEST_PORT)
	NetManager.leave_game()
	assert_eq(NetManager.host_game(TEST_PORT), OK)


func test_unanswered_join_fails_after_the_connect_timeout() -> void:
	NetManager.connect_timeout_seconds = SHORT_TIMEOUT
	watch_signals(EventBus)
	assert_eq(NetManager.join_game(TEST_ADDRESS, TEST_PORT), OK)
	await wait_seconds(SHORT_TIMEOUT + TIMEOUT_MARGIN)
	assert_false(NetManager.is_online())
	assert_true(NetManager.is_host(), "back to acting as the solo host")
	assert_signal_emitted_with_parameters(
		EventBus, "session_ended", [NetManager.END_CONNECTION_FAILED]
	)


func test_timeout_of_a_cancelled_attempt_does_not_end_the_next_one() -> void:
	NetManager.connect_timeout_seconds = SHORT_TIMEOUT
	NetManager.join_game(TEST_ADDRESS, TEST_PORT)
	NetManager.leave_game()
	NetManager.connect_timeout_seconds = LONG_TIMEOUT
	NetManager.join_game(TEST_ADDRESS, TEST_PORT)
	await wait_seconds(SHORT_TIMEOUT + TIMEOUT_MARGIN)
	assert_true(NetManager.is_online(), "the second attempt is still running")


func test_connect_timeout_leaves_a_hosted_session_alone() -> void:
	NetManager.connect_timeout_seconds = SHORT_TIMEOUT
	NetManager.join_game(TEST_ADDRESS, TEST_PORT)
	NetManager.leave_game()
	NetManager.host_game(TEST_PORT)
	await wait_seconds(SHORT_TIMEOUT + TIMEOUT_MARGIN)
	assert_true(NetManager.is_online())
	assert_true(NetManager.is_host())


func test_conditioned_deliveries_are_released_here_and_dropped_when_the_session_ends() -> void:
	var ran: Array[String] = []
	NetManager.links.configure(LINK_DELAY, 0.0, 0.0, 1)
	NetManager.links.deliver(NetManager.HOST_PEER_ID, func() -> void: ran.append("own"), true)
	assert_eq(ran, ["own"], "this peer's own deliveries are never held back")
	NetManager.links.deliver(OTHER_PEER, func() -> void: ran.append("late"), true)
	assert_eq(ran, ["own"])
	await wait_seconds(PAST_LINK_DELAY)
	assert_eq(ran, ["own", "late"], "released by NetManager's own pump")
	NetManager.host_game(TEST_PORT)
	NetManager.links.deliver(OTHER_PEER, func() -> void: ran.append("left over"), true)
	NetManager.leave_game()
	await wait_seconds(PAST_LINK_DELAY)
	assert_eq(ran, ["own", "late"], "a session's leftovers go with it")


func test_the_host_keeps_the_ground_it_was_on() -> void:
	var ground_seed: int = GameState.ground_seed
	assert_ne(ground_seed, 0)
	NetManager.host_game(TEST_PORT)
	assert_eq(GameState.world_seed, ground_seed)
	NetManager.leave_game()
	assert_eq(GameState.ground_seed, ground_seed, "leaving does not move the ground")


func test_a_client_takes_the_hosts_ground() -> void:
	watch_signals(EventBus)
	var other: int = GameState.ground_seed % GameState.MAX_WORLD_SEED + 1
	NetManager._take_world_seed(other, GameState.WorldKind.FREE)
	assert_eq(GameState.world_seed, other)
	assert_eq(GameState.ground_seed, other)
	assert_signal_emitted_with_parameters(EventBus, "ground_seed_changed", [other])
	GameState.reset()


func test_an_impossible_seed_is_not_taken() -> void:
	var ground_seed: int = GameState.ground_seed
	for wrong: int in [0, -1, GameState.MAX_WORLD_SEED + 1]:
		NetManager._take_world_seed(wrong, GameState.WorldKind.STORY)
	assert_eq(GameState.world_seed, 0)
	assert_eq(GameState.ground_seed, ground_seed)
	assert_eq(GameState.world_kind, GameState.WorldKind.FREE)


func test_a_client_learns_what_is_played_before_it_hears_of_the_ground() -> void:
	var other: int = GameState.ground_seed % GameState.MAX_WORLD_SEED + 1
	var kinds: Array[int] = []
	var note: Callable = func(_seed: int) -> void: kinds.append(GameState.world_kind)
	EventBus.ground_seed_changed.connect(note)
	watch_signals(EventBus)
	NetManager._take_world_seed(other, GameState.WorldKind.STORY)
	EventBus.ground_seed_changed.disconnect(note)
	assert_eq(kinds, [GameState.WorldKind.STORY])
	assert_signal_emitted_with_parameters(
		EventBus, "world_kind_changed", [GameState.WorldKind.STORY]
	)
	GameState.reset()
	assert_eq(GameState.world_kind, GameState.WorldKind.STORY, "leaving keeps it, as the ground")


func test_a_world_of_an_unknown_kind_is_not_taken() -> void:
	var ground_seed: int = GameState.ground_seed
	var other: int = ground_seed % GameState.MAX_WORLD_SEED + 1
	for wrong: int in [-1, GameState.WorldKind.size()]:
		NetManager._take_world_seed(other, wrong)
	assert_eq(GameState.world_seed, 0)
	assert_eq(GameState.ground_seed, ground_seed)
	assert_eq(GameState.world_kind, GameState.WorldKind.FREE)


func test_a_session_can_be_ended_for_a_reason() -> void:
	NetManager.end_session(NetManager.END_OTHER_VERSION)
	watch_signals(EventBus)
	NetManager.host_game(TEST_PORT)
	NetManager.end_session(NetManager.END_OTHER_VERSION)
	assert_false(NetManager.is_online())
	assert_signal_emit_count(EventBus, "session_ended", 1, "none while offline")
	assert_signal_emitted_with_parameters(
		EventBus, "session_ended", [NetManager.END_OTHER_VERSION]
	)
