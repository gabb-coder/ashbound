extends HealthCase
## Where the host brings a dead player back: on the respawn point for its
## place in the sorted roster, unless another player is standing on or close
## to it (players pass through each other, so it would come back inside
## them); then on the next point clear of everyone.

const FIRST: int = 5
const SECOND: int = 6
## Close enough to a point to stand in the way of a body coming back there,
## and far enough not to, m.
const IN_THE_WAY: Vector3 = Vector3(0.5, 0.0, 0.3)
const CLEAR: Vector3 = Vector3(1.0, 0.0, 0.0)


## Kills `peer_id` and lets it respawn; returns where.
func _respawn(peer_id: int) -> Vector3:
	health.advance(put_down(peer_id))
	assert_eq(health.get_condition(peer_id), DEAD)
	raised.clear()
	health.advance(health.get_vitals(peer_id).timer_ends_at)
	var back: Array[Array] = raised.of(&"player_respawned")
	assert_eq(back.size(), 1, "respawned")
	return back[0][1] if back.size() == 1 else Vector3.INF


## SECOND's own point: it is second in the sorted roster [5, 6].
func _own_point() -> Vector3:
	return health.settings.respawn_point(1)


func test_a_dead_player_respawns_on_its_own_point_when_it_is_clear() -> void:
	add_teammate(FIRST, _own_point() + CLEAR)
	add_teammate(SECOND)
	assert_eq(_respawn(SECOND), _own_point())


func test_a_teammate_standing_on_the_point_sends_the_respawn_to_the_next() -> void:
	add_teammate(FIRST, _own_point() + IN_THE_WAY)
	add_teammate(SECOND)
	assert_eq(_respawn(SECOND), health.settings.respawn_point(2))


func test_the_next_point_is_passed_over_too_if_someone_stands_there() -> void:
	add_teammate(FIRST, _own_point())
	add_teammate(SECOND)
	GameState.set_player_position(LOCAL, health.settings.respawn_point(2))
	assert_eq(_respawn(SECOND), health.settings.respawn_point(3))


func test_the_dead_player_lying_on_its_own_point_does_not_keep_itself_off_it() -> void:
	add_teammate(FIRST)
	add_teammate(SECOND, _own_point())
	assert_eq(_respawn(SECOND), _own_point())
