class_name HealthCase
extends GutTest
## Shared by the tests of player health judged on this peer, which is the
## host while offline: Combat's own PlayerHealth with recognisable test
## sounds, a log of what it raises, and teammates who are only roster
## entries with a position (no Player, no connection). What crosses a real
## connection is in test_player_health_net.gd.

const LOCAL: int = NetManager.HOST_PEER_ID
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const DEAD: PlayerCondition.Kind = PlayerCondition.Kind.DEAD
## Where the local player stands in these tests, canonical m.
const LOCAL_AT: Vector3 = Vector3(10.0, 0.0, -4.0)
## How far a session time read in a test may be from one read inside
## PlayerHealth during the same step, s.
const CLOCK_SLACK: float = 0.05

var health: PlayerHealth
var raised: HealthSignalLog
var hurt_sound: SoundSet = SoundFixtures.sound(&"test_hurt")
var revive_sound: SoundSet = SoundFixtures.sound(&"test_revive")

var _saved_settings: PlayerHealthSettings
var _teammates: Array[int] = []


func before_each() -> void:
	health = Combat.player_health
	_saved_settings = health.settings
	var settings: PlayerHealthSettings = _saved_settings.duplicate()
	settings.hurt_sound = hurt_sound
	settings.revive_sound = revive_sound
	health.settings = settings
	health._reset_entries()
	GameState.set_player_position(LOCAL, LOCAL_AT)
	raised = HealthSignalLog.new()
	raised.start()


func after_each() -> void:
	raised.stop()
	NetManager.leave_game()
	for peer_id: int in _teammates:
		GameState.remove_player(peer_id)
		GameState.clear_player_position(peer_id)
	_teammates.clear()
	GameState.clear_player_position(LOCAL)
	health.settings = _saved_settings
	health._reset_entries()


## A teammate in the roster standing at `at` (canonical).
func add_teammate(peer_id: int, at: Vector3 = LOCAL_AT) -> void:
	_teammates.append(peer_id)
	GameState.add_player(peer_id)
	GameState.set_player_position(peer_id, at)


## Puts `peer_id` down with one blow; returns when they will bleed out.
func put_down(peer_id: int) -> float:
	assert_true(health.damage(peer_id, health.settings.max_health, LOCAL_AT, &"test"))
	assert_eq(health.get_condition(peer_id), DOWNED)
	return health.get_vitals(peer_id).timer_ends_at


func now() -> float:
	return NetManager.session_time()
