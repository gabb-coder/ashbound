extends StoryPacksCase
## Where the story's animals come in: in the real yard, for every real vent,
## out of sight of players standing at it, 35 to 90 m off, on ground they can
## walk from; and, with nowhere hidden, as far from every eye as it can be.

const SETTINGS: PackCueSettings = preload("res://src/story/default_pack_cue.tres")
## Where up to four players stand round a vent, m.
const ROUND: Array[Vector3] = [
	Vector3(1.0, 0.0, 1.0), Vector3(-3.0, 0.0, 2.0), Vector3(2.0, 0.0, -4.0),
	Vector3(-2.0, 0.0, -2.0),
]
const NEAREST: float = 35.0
const FURTHEST: float = 90.0
## How much of an animal is looked for, m: from its paws to its plates, and
## from its nose to its tail.
const HEIGHTS: Array[float] = [0.2, 0.6, 1.2]
const LENGTHS: Array[float] = [-1.0, 0.0, 1.2]


## Whether `player` sees any of an animal at `at` facing `towards`, worked
## out apart from PackCuePlace.
func _sees(player: Player, at: Vector3, towards: Vector3) -> bool:
	var ahead: Vector3 = (towards - at) * Vector3(1.0, 0.0, 1.0)
	var space: PhysicsDirectSpaceState3D = container.get_world_3d().direct_space_state
	for height: float in HEIGHTS:
		for length: float in LENGTHS:
			var part: Vector3 = at + Vector3.UP * height + ahead.normalized() * length
			if not WorldRay.is_blocked(space, player.get_eye_position(), part):
				return true
	return false


func test_packs_come_in_unseen_and_can_walk_to_each_vent() -> void:
	await _yard()
	var players: Array[Player] = []
	for index: int in ROUND.size():
		players.append(_player(index + 2, VENT_TWO + ROUND[index]))
	var worst: int = 0
	for wanted: Array in [
		[VENT_TWO, NORTH, ARCH_THREE], [VENT_FIVE, NORTH, ARCH_THREE],
		[VENT_SIX, EAST, EAST_THREE], [VENT_SIX, NORTH, ARCH_THREE],
	]:
		var vent: Vector3 = wanted[0]
		for index: int in players.size():
			players[index].global_position = vent + ROUND[index]
		# So that rays meet nothing that has yet to move.
		await wait_physics_frames(2)
		story.call_pack(wanted[1], vent, wanted[2])
		await _until_all_came()
		for number: int in wanted[2]:
			var monster: Monster = story.get_animal(number)
			assert_not_null(monster, "animal %d came to %s" % [number, vent])
			if monster == null:
				continue
			var at: Vector3 = _starts[monster.get_target_id()]
			var what: String = "%d for %s from %s" % [number, vent, at]
			assert_between(at.distance_to(vent), NEAREST - 1.0, FURTHEST + 1.0, what)
			for player: Player in players:
				if _sees(player, at, vent):
					worst += 1
			var way: PackedVector3Array = container.baker.find_path(at, vent)
			assert_gt(way.size(), 0, what)
			assert_lt(way[-1].distance_to(vent), 4.0, "%s: it can get there" % what)
			gut.p(what)
		for monster: Monster in Combat.enemies.get_monsters():
			Combat.enemies.despawn(monster)
		await wait_physics_frames(2)
	assert_eq(worst, 0, "nobody saw one appear")


## The whole of it on open ground, with a wall that hides what is north of
## z = -50 unless `walled` is off.
func _place(walled: bool) -> PackCuePlace:
	var ground: Callable = func(point: Vector3) -> Vector3: return point
	var way: Callable = func(from: Vector3, to: Vector3) -> PackedVector3Array:
		return PackedVector3Array([from, to])
	var blocked: Callable = func(_from: Vector3, to: Vector3) -> bool:
		return walled and to.z < -50.0
	return PackCuePlace.new(SETTINGS, ground, way, blocked)


func test_it_takes_the_hidden_place_nearest_the_den() -> void:
	var den: Vector3 = Vector3(0.0, 0.0, -60.0)
	var eyes: PackedVector3Array = [Vector3(0.0, 1.6, 0.0)]
	var first: Vector3 = _place(true).find(Vector3.ZERO, den, PackedVector3Array(), eyes)
	assert_almost_eq(first, den, Vector3.ONE * 0.01)
	var taken: PackedVector3Array = [first]
	var second: Vector3 = _place(true).find(Vector3.ZERO, den, taken, eyes)
	assert_between(second.distance_to(first), 2.5, 7.5, "beside the first, not on it")


func test_it_never_comes_in_a_few_steps_from_anyone() -> void:
	var den: Vector3 = Vector3(0.0, 0.0, -60.0)
	var by_den: PackedVector3Array = [Vector3(0.0, 1.6, 0.0), Vector3(4.0, 1.6, -62.0)]
	var at: Vector3 = _place(true).find(Vector3.ZERO, den, [], by_den)
	assert_lt(at.z, -50.0, "hidden")
	assert_gte(at.distance_to(by_den[1]), SETTINGS.clear_of_players, "though one is at the den")
	assert_lt(at.distance_to(den), SETTINGS.clear_of_players + 8.0, "and still from its side")


func test_with_everywhere_hidden_near_someone_it_is_the_furthest_hidden_place() -> void:
	var place: PackCuePlace = _place(true)
	place._is_blocked = func(_from: Vector3, to: Vector3) -> bool:
		return to.z < -40.0 and to.z > -60.0 and absf(to.x) < 8.0
	var eyes: PackedVector3Array = [Vector3(1.0, 1.6, -49.0)]
	var at: Vector3 = place.find(Vector3.ZERO, Vector3(0.0, 0.0, -50.0), [], eyes)
	assert_almost_eq(at, Vector3(-5.0, 0.0, -55.0), Vector3.ONE * 0.01, "hidden before far")


func test_one_by_the_arch_does_not_have_a_pack_come_in_beside_them() -> void:
	await _yard()
	_player(2, VENT_TWO + ROUND[0])
	var guard: Player = _player(3, Vector3(-8.0, 0.0, -75.0))
	await wait_physics_frames(2)
	for number: int in ARCH_THREE:
		if number == ARCH_THREE[-1]:
			# The dead still see the yard.
			_set_dead(3)
		story.call_pack(NORTH, VENT_TWO, [number])
		await _until_all_came()
		var at: Vector3 = _starts[story.get_animal(number).get_target_id()]
		assert_gte(at.distance_to(guard.get_eye_position()), SETTINGS.clear_of_players)
		assert_false(_sees(guard, at, VENT_TWO))
		# Round the back of where that one came in.
		guard.global_position = at + Vector3(0.0, 0.0, -4.0)
		await wait_physics_frames(2)


func test_with_nowhere_hidden_it_is_as_far_from_every_eye_as_can_be() -> void:
	var eyes: PackedVector3Array = [Vector3(0.0, 1.6, 0.0), Vector3(20.0, 1.6, 0.0)]
	var at: Vector3 = _place(false).find(Vector3.ZERO, Vector3(40.0, 0.0, 0.0), [], eyes)
	assert_almost_eq(at, Vector3(-90.0, 0.0, 0.0), Vector3.ONE * 0.01)


func test_a_place_with_no_way_from_it_is_passed_over() -> void:
	var place: PackCuePlace = _place(true)
	var den: Vector3 = Vector3(0.0, 0.0, -60.0)
	place._way = func(from: Vector3, to: Vector3) -> PackedVector3Array:
		return PackedVector3Array() if from.x < 9.0 else PackedVector3Array([from, to])
	var at: Vector3 = place.find(Vector3.ZERO, den, [], [Vector3(0.0, 1.6, 0.0)])
	assert_almost_eq(at, Vector3(10.0, 0.0, -60.0), Vector3.ONE * 0.01)
	place._way = func(_from: Vector3, _to: Vector3) -> PackedVector3Array:
		return PackedVector3Array()
	assert_false(place.find(Vector3.ZERO, den, [], []).is_finite(), "no way from anywhere")


func test_every_part_of_it_must_be_hidden() -> void:
	var place: PackCuePlace = _place(true)
	place._is_blocked = func(_from: Vector3, to: Vector3) -> bool: return to.y < 1.0
	assert_true(place.is_seen(Vector3.ZERO, Vector3.FORWARD, [Vector3(9.0, 1.6, 0.0)]))
	place._is_blocked = func(_from: Vector3, to: Vector3) -> bool: return to.z > -0.5
	assert_true(place.is_seen(Vector3.ZERO, Vector3.FORWARD, [Vector3(9.0, 1.6, 0.0)]), "a nose")
	assert_false(place.is_seen(Vector3.ZERO, Vector3.FORWARD, []), "nobody looks")
