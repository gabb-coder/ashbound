extends CombatCase
## How a hunter closes on its quarry, on the host, offline, on baked ground:
## between its decisions it keeps to the way it chose, so it closes at its
## stalking pace, not only on the ticks it decides.

## The quarry stands this far ahead, m: inside stalk_radius, so it stalks.
const QUARRY_AHEAD: float = 10.0
## How long it is watched closing in, s, and how near its pace it must come.
const WATCH_SECONDS: float = 2.0
const PACE_SHARE: float = 0.9


func test_a_hunter_closes_at_its_stalking_pace() -> void:
	var monster: Monster = await _engaged(QUARRY_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var fastest: float = 0.0
	for frame: int in _ticks(WATCH_SECONDS):
		await get_tree().physics_frame
		if monster.state == HUNT:
			fastest = maxf(fastest, _speed(monster))
	var pace: float = monster.archetype.stalk_speed
	gut.p("Closed at up to %.2f m/s (stalks at %.1f)" % [fastest, pace])
	assert_gte(fastest, pace * PACE_SHARE, "at its stalking pace")
	assert_lte(fastest, pace + AT_REST, "and no faster")
