extends CombatCase
## A whole pack on the hunt, on baked ground: three Ashmaws that come at one
## player keep clear of each other as they circle, close in and trade places.

const PACKMATES: Array[Vector3] = [Vector3(3.0, 0.0, 1.0), Vector3(-3.0, 0.0, 1.0)]
const QUARRY_AHEAD: float = 9.0
const WATCH_SECONDS: float = 12.0
## The walking quarry's pace across the pack, m/s.
const PACE: float = 2.0
## Bodies take time to turn aside, so two walking may cut in this much on
## min_spacing, m.
const SLACK: float = 0.3


func test_three_hunting_a_player_who_stands_keep_their_spacing() -> void:
	await _hunt_and_measure(0.0)


func test_three_hunting_a_player_who_walks_keep_their_spacing() -> void:
	await _hunt_and_measure(PACE)


func _hunt_and_measure(pace: float) -> void:
	var pack: Array[Monster] = []
	for offset: Vector3 in PACKMATES:
		pack.append(_brainy(STAND_AT + offset))
	pack.append(await _engaged(QUARRY_AHEAD))
	assert_not_null(pack[-1], "it hunts")
	if pack[-1] == null:
		return
	var nearest: float = INF
	var hunting: int = 0
	var start: Vector3 = victim.get_world_position()
	for tick: int in _ticks(WATCH_SECONDS):
		var seconds: float = tick / float(Engine.physics_ticks_per_second)
		_pose(victim, start + Vector3(pingpong(seconds * pace, 8.0) - 4.0 * signf(pace), 0.0, 0.0))
		await wait_physics_frames(1)
		var walking: Array[Monster] = pack.filter(
			func(monster: Monster) -> bool: return monster.state == HUNT
		)
		hunting = maxi(hunting, walking.size())
		for one: int in walking.size():
			for other: int in range(one + 1, walking.size()):
				var apart: Vector3 = (
					walking[one].get_world_position() - walking[other].get_world_position()
				)
				nearest = minf(nearest, _flat(apart))
	gut.p("Nearest two hunters came: %.2f m" % nearest)
	assert_eq(hunting, pack.size(), "all of them hunt at once")
	assert_gt(nearest, archetype.min_spacing - SLACK, "none crowds another")
