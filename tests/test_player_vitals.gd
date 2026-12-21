extends GutTest
## The rules of one player's health and condition, with no scene: going
## down, bleeding out, dying, respawning, being revived and being protected.

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const DEAD: PlayerCondition.Kind = PlayerCondition.Kind.DEAD
## Any session time well past zero, s.
const NOW: float = 100.0
const REVIVER: int = 7

var _settings: PlayerHealthSettings
var _vitals: PlayerVitals


func before_each() -> void:
	_settings = load("res://src/player/default_player_health.tres")
	_vitals = PlayerVitals.new(_settings.max_health)


func _downed_at(now: float, others_alive: bool = true) -> void:
	assert_true(_vitals.take(_settings.max_health, now, others_alive, _settings))


func test_the_defaults_are_the_designed_values() -> void:
	assert_eq(_settings.max_health, 100.0)
	assert_eq(_settings.bleed_out_seconds, 30.0)
	assert_eq(_settings.solo_bleed_out_seconds, 8.0)
	assert_eq(_settings.wipe_bleed_out_seconds, 8.0)
	assert_eq(_settings.respawn_seconds, 8.0)
	assert_eq(_settings.revive_seconds, 4.0)
	assert_eq(_settings.revived_health_share, 0.3)
	assert_eq(_settings.protection_seconds, 1.5)
	assert_eq(_settings.revive_range + _settings.revive_tolerance, 2.5)
	assert_eq(_settings.respawn_point(2), Vector3(4.0, 0.0, 0.0), "the spawner's 2 m slots")
	assert_lt(_settings.respawn_clearance * 2.0, _settings.respawn_spacing.length(),
		"one player stands in the way of one respawn point at most")


func test_a_hit_takes_health_and_only_zero_puts_the_player_down() -> void:
	assert_false(_vitals.take(60.0, NOW, true, _settings))
	assert_eq(_vitals.health, 40.0)
	assert_eq(_vitals.condition, ALIVE)
	assert_true(_vitals.take(55.0, NOW, true, _settings), "more than is left")
	assert_eq(_vitals.health, 0.0, "never below zero")
	assert_eq(_vitals.condition, DOWNED)


func test_a_teammate_up_gives_30_seconds_and_alone_gives_8() -> void:
	_downed_at(NOW, true)
	assert_eq(_vitals.timer_ends_at, NOW + 30.0)
	_vitals = PlayerVitals.new(_settings.max_health)
	_downed_at(NOW, false)
	assert_eq(_vitals.timer_ends_at, NOW + 8.0)


func test_a_wipe_cuts_long_bleed_outs_and_leaves_short_ones() -> void:
	_downed_at(NOW)
	assert_true(_vitals.shorten_for_wipe(NOW + 1.0, _settings))
	assert_eq(_vitals.timer_ends_at, NOW + 9.0)
	assert_false(_vitals.shorten_for_wipe(NOW + 2.0, _settings), "already sooner")
	assert_eq(_vitals.timer_ends_at, NOW + 9.0)
	var alive: PlayerVitals = PlayerVitals.new(_settings.max_health)
	assert_false(alive.shorten_for_wipe(NOW, _settings), "only the downed")


func test_bleeding_out_kills_and_the_dead_respawn_at_full_after_8_seconds() -> void:
	_downed_at(NOW)
	assert_eq(_vitals.expire(NOW + 29.9, _settings), PlayerVitals.NO_CHANGE)
	assert_eq(_vitals.expire(NOW + 30.0, _settings), DEAD)
	assert_eq(_vitals.timer_ends_at, NOW + 38.0)
	assert_eq(_vitals.expire(NOW + 37.9, _settings), PlayerVitals.NO_CHANGE)
	assert_eq(_vitals.expire(NOW + 38.0, _settings), ALIVE)
	assert_eq(_vitals.health, 100.0)
	assert_true(_vitals.is_protected(NOW + 39.0))


func test_a_finished_revive_brings_the_player_back_at_30() -> void:
	_downed_at(NOW)
	_vitals.set_revive(REVIVER, NOW + 1.0, NOW + 5.0)
	assert_eq(_vitals.expire(NOW + 4.9, _settings), PlayerVitals.NO_CHANGE)
	assert_eq(_vitals.expire(NOW + 5.0, _settings), ALIVE)
	assert_eq(_vitals.health, 30.0)
	assert_eq(_vitals.timer_ends_at, NOW + 6.5, "protected for 1.5 s")
	assert_false(_vitals.is_being_revived(), "the revive is over")


## Whichever was due first wins when a slow tick finds both due.
func test_a_revive_due_after_the_bleed_out_comes_too_late() -> void:
	_downed_at(NOW, false)
	_vitals.set_revive(REVIVER, NOW + 6.0, NOW + 10.0)
	assert_eq(_vitals.expire(NOW + 11.0, _settings), DEAD)
	assert_false(_vitals.is_being_revived())


func test_damage_is_ignored_while_downed_dead_or_protected() -> void:
	_downed_at(NOW)
	assert_false(_vitals.accepts(10.0, NOW + 1.0), "downed")
	assert_false(_vitals.take(10.0, NOW + 1.0, true, _settings))
	_vitals.expire(NOW + 30.0, _settings)
	assert_false(_vitals.accepts(10.0, NOW + 31.0), "dead")
	_vitals.revive(NOW + 40.0, _settings)
	assert_false(_vitals.accepts(10.0, NOW + 41.0), "protected")
	assert_false(_vitals.take(10.0, NOW + 41.0, true, _settings))
	assert_eq(_vitals.health, 30.0)


func test_protection_ends_after_its_time() -> void:
	_vitals.respawn(NOW, _settings)
	assert_true(_vitals.is_protected(NOW + 1.49))
	assert_false(_vitals.is_protected(NOW + 1.5))
	assert_true(_vitals.accepts(10.0, NOW + 1.5))
	assert_false(_vitals.take(10.0, NOW + 1.5, true, _settings))
	assert_eq(_vitals.health, 90.0)


func test_only_a_real_positive_hit_lands() -> void:
	for amount: float in [0.0, -5.0, NAN, INF]:
		assert_false(_vitals.accepts(amount, NOW), str(amount))
		_vitals.take(amount, NOW, true, _settings)
	assert_eq(_vitals.health, 100.0)


func test_anything_but_downed_ends_a_revive_and_a_copy_stands_alone() -> void:
	_downed_at(NOW)
	_vitals.set_revive(REVIVER, NOW, NOW + 4.0)
	var copy: PlayerVitals = _vitals.copy()
	assert_eq(copy.reviver_peer_id, REVIVER)
	assert_eq(copy.revive_ends_at, NOW + 4.0)
	copy.set_state(DEAD, 0.0, NOW + 8.0)
	assert_false(copy.is_being_revived())
	assert_eq(_vitals.condition, DOWNED, "the original is untouched")
	assert_true(_vitals.is_being_revived())


func test_the_hurt_sound_is_never_quieter_than_its_floor() -> void:
	var graze: float = _settings.hurt_full_damage * 0.1
	assert_eq(_settings.hurt_loudness(graze), _settings.hurt_min_loudness, "a graze is still heard")
	assert_almost_eq(_settings.hurt_loudness(_settings.hurt_full_damage * 0.75), 0.75, 1e-6)
	assert_eq(_settings.hurt_loudness(_settings.hurt_full_damage * 2.0), 1.0)
