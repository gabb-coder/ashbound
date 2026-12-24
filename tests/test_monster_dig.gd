extends FarmCase
## Digging (MonsterStateId.Id.DIG, DigState, DigPlaces, DigMotion): blind
## fetchers called by a ring in the tin barn go to it, dig at its wall side by
## side, each at its own place, keep at it for as long as it goes on ringing
## and a while after, and then go home. It hurts nobody, and it is dropped for
## a player felt close by.

const BARN: Vector2 = TestFarm.BARN
## The barn's half size, m.
const HALF: Vector2 = Vector2(7.0, 4.5)
const YARD: Array[Vector2] = [Vector2(-10, -4), Vector2(-3, -9), Vector2(3, -2)]

var _dig_seconds: float
## How long it has been playing, by the ticks, s.
var _played: float = 100.0


func before_each() -> void:
	await super()
	_dig_seconds = kind.dig.dig_seconds


func after_each() -> void:
	kind.dig.dig_seconds = _dig_seconds
	NetManager.clock.reset()
	super()


## The session's clock goes with the ticks, however slow the computer is.
func _physics_process(_delta: float) -> void:
	_played += 1.0 / 60.0
	var now: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(now, _played, now)


func test_strokes_come_in_bursts_paw_after_paw() -> void:
	var dig: DigSettings = DigSettings.new()
	var burst: float = dig.burst_strokes * dig.stroke_seconds
	var last: int = 0
	for tick: int in 1200:
		var t: float = tick / 60.0
		var stroke: Vector2 = DigMotion.stroke_at(dig, t)
		var struck: int = DigMotion.struck_by(dig, t)
		assert_between(struck - last, 0, 1)
		last = struck
		if stroke.x >= 0.0:
			assert_eq(struck, int(stroke.x) + (1 if stroke.y >= DigMotion.UP_BY else 0), "at %f" % t)
	assert_almost_eq(DigMotion.bent(dig, dig.ease_seconds + burst * 0.5), 1.0, 0.001)
	assert_almost_eq(DigMotion.bent(dig, dig.ease_seconds + burst + 0.7), 0.0, 0.001)
	for edge: float in [0.0, 1.0]:
		assert_almost_eq(DigMotion.paw_at(edge).length(), 0.0, 0.001)


func test_a_ring_brings_all_three_to_dig_side_by_side() -> void:
	set_fast(true)
	var pack: Array[Monster] = _pack()
	await pass_time(0.5)
	_ring(Vector2(HALF.x, 0.5))
	var all: bool = await until(func() -> bool: return _digging(pack) == 3, 40.0)
	assert_true(all, "digging: %s" % [pack.map(func(m: Monster) -> Array: return states_of(m))])
	await pass_time(1.0)
	var spacing: float = INF
	for monster: Monster in pack:
		var off: Vector2 = offset_of(monster) - BARN
		var clear: float = maxf(absf(off.x) - HALF.x, absf(off.y) - HALF.y)
		assert_almost_eq(clear, kind.dig.stand_off, 0.12, "its place, %.2f m out" % clear)
		var wall: Vector3 = monster.state_param - monster.get_world_position()
		var facing: Vector3 = MonsterMotor.forward_of(monster.motor.facing)
		assert_gt(facing.dot(Vector3(wall.x, 0, wall.z).normalized()), 0.97, "square to the wall")
		assert_lt(monster.velocity.length(), 0.05, "it stands to its work")
		for other: Monster in pack:
			if other != monster:
				spacing = minf(spacing, offset_of(other).distance_to(offset_of(monster)))
	gut.p("Nearest two are %.2f m apart" % spacing)
	assert_gt(spacing, 1.5)
	gut.p("Where: %s" % [pack.map(func(m: Monster) -> Array: return [offset_of(m) - BARN, m.state_param - TestFarm.middle()])])


func test_it_goes_on_while_it_rings_and_then_goes_home() -> void:
	kind.dig.dig_seconds = 3.0
	var pack: Array[Monster] = [blind(BARN + Vector2(12, 0))]
	await pass_time(0.3)
	_ring(Vector2(HALF.x, 0.0))
	assert_true(await until(func() -> bool: return _digging(pack) == 1, 10.0), "it digs")
	for again: int in 2:
		await pass_time(2.0)
		_ring(Vector2(HALF.x, 1.0))
	await pass_time(2.0)
	assert_eq(pack[0].state, Id.DIG, "each ring starts its time again")
	assert_eq(states_of(pack[0]).count(Id.INVESTIGATE), 1, "without starting over")
	assert_true(await until(func() -> bool: return _listening(pack) == 1, 3.0), "then it stops")
	assert_true(await until(func() -> bool: return pack[0].state == Id.ROAM, 5.0), "and goes")


## Each has the wind's roof and somebody's ring at the same wall: the ring
## holds it for longer, and the roof never cuts that short.
func test_the_roof_holds_it_for_less_than_a_players_ring() -> void:
	assert_eq(kind.dig.seconds_after(&"impact_tin"), 25.0)
	assert_eq(kind.dig.seconds_after(&"impact_tin_roof"), 5.0)
	kind.dig.dig_seconds = 9.0
	var pack: Array[Monster] = [blind(BARN + Vector2(12, 0))]
	await pass_time(0.3)
	_ring(Vector2(HALF.x, 0.0), &"impact_tin_roof")
	var roof: float = await _time_digging(pack)
	assert_almost_eq(roof, 5.0, 0.2)
	_ring(Vector2(HALF.x, 0.0), &"impact_tin")
	assert_true(await until(func() -> bool: return _digging(pack) == 1, 1.0), "at once, from listening")
	await pass_time(1.0)
	_ring(Vector2(HALF.x, 0.0), &"impact_tin_roof")
	assert_almost_eq(1.0 + await _time_digging(pack), 9.0, 0.2)


## Somebody walks where it could just not be heard any other time.
func test_it_listens_harder_when_it_has_just_stopped() -> void:
	kind.dig.linger[&"impact_tin_roof"] = 1.0
	var pack: Array[Monster] = [blind(BARN + Vector2(12, 0))]
	await pass_time(0.3)
	_ring(Vector2(HALF.x, 0.0), &"impact_tin_roof")
	assert_true(await until(func() -> bool: return _digging(pack) == 1, 10.0), "it digs")
	var step: Callable = func() -> void:
		sound(&"footstep_dirt", 14.0, offset_of(pack[0]) + Vector2(31.0, 0))
	step.call()
	await pass_time(0.3)
	assert_eq(_digging(pack), 1, "it hears no steps as it digs")
	assert_true(await until(func() -> bool: return _listening(pack) == 1, 3.0), "it stops")
	await pass_time(0.5)
	step.call()
	await pass_time(0.3)
	assert_eq(pack[0].state, Id.INVESTIGATE, "a step %.0f m off" % 31.0)
	kind.dig.linger[&"impact_tin_roof"] = 5.0
	pack[0].set_state(Id.ROAM)
	await pass_time(0.3)
	step.call()
	await pass_time(0.3)
	assert_eq(pack[0].state, Id.ROAM, "not at any other time")


## Tin that rang high up: it digs at the wall on its own side.
func test_what_rang_overhead_brings_it_to_the_nearest_side() -> void:
	set_fast(true)
	var monster: Monster = blind(BARN + Vector2(-9, 12))
	await pass_time(0.3)
	sound(&"impact_tin", 120.0, BARN + Vector2(HALF.x - 1.0, 0), 4.5)
	assert_true(await until(func() -> bool: return _digging([monster]) == 1, 15.0), "it digs")
	assert_almost_eq(offset_of(monster).y, BARN.y + HALF.y + kind.dig.stand_off, kind.dig.ground_slack)


func test_shots_do_not_take_it_off_and_a_player_close_by_does() -> void:
	var pack: Array[Monster] = [blind(BARN + Vector2(12, 0))]
	await pass_time(0.3)
	_ring(Vector2(HALF.x, 0.0))
	assert_true(await until(func() -> bool: return _digging(pack) == 1, 10.0), "it digs")
	sound(&"rifle_fire", 150.0, BARN + Vector2(40, 0), 1.5)
	await pass_time(1.0)
	assert_eq(pack[0].state, Id.DIG)
	person(offset_of(pack[0]) + Vector2(3.0, 0))
	assert_true(await until(func() -> bool: return pack[0].state == Id.HOWL, 3.0), "it is felt")


func test_a_ring_with_no_wall_there_is_searched() -> void:
	var monster: Monster = blind(Vector2(4, 24))
	await pass_time(0.3)
	sound(&"impact_tin", 120.0, Vector2(16, 34))
	assert_true(await until(func() -> bool: return monster.state == Id.SEARCH, 10.0))


func test_there_is_room_for_many_round_the_barn() -> void:
	var monster: Monster = blind(BARN + Vector2(12, 0))
	await pass_time(0.3)
	var brain: MonsterBrain = MonsterBrain.of(monster)
	var counts: Array[int] = []
	for side: Vector2 in [Vector2(HALF.x, 0), Vector2(0, HALF.y), Vector2(-HALF.x, 0), Vector2(0, -HALF.y)]:
		var at: Vector3 = TestFarm.ground_at(BARN + side) + Vector3.UP
		var others: Array[Monster] = []
		while others.size() < 12:
			var place: Vector3 = DigPlaces.pick(brain, at)
			if not place.is_finite():
				break
			for taken: Vector3 in others.map(func(one: Monster) -> Vector3: return one.state_param):
				assert_gt(place.distance_to(taken), kind.dig.spacing * 0.8, "no two on one spot")
			var other: Monster = farm.spawn_here(-1, place, 0.0)
			other.set_state(Id.DIG, place, MonsterStateId.DIG_GOING)
			others.append(other)
			# Who is there is worked out once a tick.
			await get_tree().physics_frame
		counts.append(others.size())
		for other: Monster in others:
			other.free()
	gut.p("Places at the barn's east, south, west and north walls: %s" % [counts])
	for count: int in counts:
		assert_gte(count, 3)


func test_every_stroke_is_heard_once_and_calls_nobody() -> void:
	var monster: Monster = blind(BARN + Vector2(HALF.x + kind.dig.stand_off, 0), PI * 0.5)
	var heard: Array[float] = []
	var listen: Callable = func(set_: SoundSet, _at: Vector3, _loud: float, _maker: int) -> void:
		if set_ == kind.dig.sound:
			heard.append(monster.pose_time - monster.state_started_at)
	EventBus.noise_made.connect(listen)
	var puffs: Array[Node] = []
	var look: Callable = func(node: Node) -> void:
		if node is ImpactBurst:
			puffs.append(node)
	get_tree().node_added.connect(look)
	var camera: Camera3D = autofree(Camera3D.new())
	add_child(camera)
	camera.make_current()
	camera.global_position = monster.global_position + Vector3.UP * 5.0
	var wall: Vector3 = TestFarm.ground_at(BARN + Vector2(HALF.x, 0))
	monster.set_state(Id.DIG, wall, MonsterStateId.DIG_DIGGING)
	await pass_time(4.0)
	assert_eq(puffs.size(), heard.size(), "each throws up dust")
	camera.global_position = monster.global_position + Vector3.UP * (kind.dig.dust_within + 5.0)
	await pass_time(2.0)
	assert_gt(heard.size(), puffs.size(), "but not for somebody so far off")
	get_tree().node_added.disconnect(look)
	EventBus.noise_made.disconnect(listen)
	var t: float = monster.pose_time - monster.state_started_at
	assert_almost_eq(heard.size(), DigMotion.struck_by(kind.dig, t), 1)
	assert_eq(NoiseRules.classify(kind.dig.sound, kind.perception), Percept.Kind.NONE)
	assert_eq(monster.state, Id.DIG)


func _pack() -> Array[Monster]:
	var pack: Array[Monster] = []
	for index: int in YARD.size():
		pack.append(blind(YARD[index], 0.0, index))
	return pack


func _digging(pack: Array[Monster]) -> int:
	return pack.filter(func(monster: Monster) -> bool:
		return monster.state == Id.DIG and monster.state_aux == MonsterStateId.DIG_DIGGING
	).size()


func _listening(pack: Array[Monster]) -> int:
	return pack.filter(func(monster: Monster) -> bool:
		return monster.state == Id.DIG and monster.state_aux == MonsterStateId.DIG_LISTENING
	).size()


## How long the first of `pack` digs from when it next does, s.
func _time_digging(pack: Array[Monster]) -> float:
	if not await until(func() -> bool: return _digging(pack) == 1, 10.0):
		return INF
	var ticks: int = 0
	while _digging(pack) == 1 and ticks < 1800:
		ticks += 1
		await get_tree().physics_frame
	return ticks / 60.0


func _ring(offset: Vector2, id: StringName = &"impact_tin") -> void:
	sound(id, 120.0, BARN + offset, 1.5)
