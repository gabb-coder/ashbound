extends SightCase
## What monsters hear through their pack's Hearing, on the host (offline
## here): sounds made through Sounds.make, as the game makes them, reach
## each monster's Perception as percepts of their kind, culled by distance
## before any ray, through cover at 0.45 of the distance, at most 24 rays a
## tick, one sound repeated close by heard once, misplaced by each monster's
## own seeded ear, and whoever made the sound makes no difference.

const RIFLE: SoundSet = preload("res://src/audio/sets/rifle_fire.tres")
const IMPACT_DIRT: SoundSet = preload("res://src/audio/sets/impact_dirt.tres")
const STEP_DIRT: SoundSet = preload("res://src/audio/sets/footstep_dirt.tres")
const HOWL: SoundSet = preload("res://src/audio/sets/ashmaw_howl.tres")
const FLY_BY: SoundSet = preload("res://src/audio/sets/round_fly_by.tres")
const HEARING_SCRIPT: String = "res://src/enemies/ai/hearing.gd"
const EXACT: float = 0.001
## A test sound's hearing radius, m: heard 28 m off in the open, 12.6 m
## through cover.
const TEST_RADIUS: float = 20.0
const BUDGET: int = 24

var _hearing: Hearing
var _listening: Array[Monster] = []


func before_each() -> void:
	super.before_each()
	_listening = []
	_hearing = Hearing.new()
	_hearing.listen_for(func() -> Array[Monster]: return _listening)
	add_child_autofree(_hearing)


## A listening monster at `at`, settled.
func _listener(at: Vector3 = STAND_AT) -> Perception:
	var monster: Monster = _monster(null, at)
	_listening.append(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	return _perception(monster)


## A point `distance` m from `perception`'s head, `angle` degrees left of
## where it looks, at head height, canonical.
func _from_head(perception: Perception, distance: float, angle: float = 0.0) -> Vector3:
	var head: Vector3 = WorldOrigin.to_world(perception.head_position())
	var ahead: Vector3 = perception.sight.look_direction()
	return head + ahead.rotated(Vector3.UP, deg_to_rad(angle)) * distance


## What `perception` took in once the sounds made so far were judged.
func _heard(perception: Perception) -> Array[Percept]:
	await wait_physics_frames(1)
	return perception.take_percepts()


func _test_sound(id: StringName, radius: float = TEST_RADIUS) -> SoundSet:
	var sound: SoundSet = SoundFixtures.sound(id)
	sound.hearing_radius = radius
	return sound


func test_sounds_are_heard_as_their_kind_and_the_packs_own_not_at_all() -> void:
	var perception: Perception = await _listener()
	Sounds.make(RIFLE, _from_head(perception, 30.0, 0.0))
	Sounds.make(IMPACT_DIRT, _from_head(perception, 20.0, 40.0))
	Sounds.make(STEP_DIRT, _from_head(perception, 10.0, -40.0))
	Sounds.make(_test_sound(&"ashmaw_howl", 60.0), _from_head(perception, 40.0, 90.0))
	Sounds.make(_test_sound(&"ashmaw_step", 12.0), _from_head(perception, 3.0, 180.0))
	Sounds.make(FLY_BY, _from_head(perception, 2.0, -90.0))
	var heard: Dictionary[StringName, Percept] = {}
	for percept: Percept in await _heard(perception):
		heard[percept.sound_id] = percept
	assert_eq(heard.size(), 4, "not the pack's step, nor a round passing")
	assert_eq(heard[&"rifle_fire"].kind, Percept.Kind.THREAT)
	assert_almost_eq(heard[&"rifle_fire"].certainty, 0.8, EXACT)
	assert_eq(heard[&"impact_dirt"].kind, Percept.Kind.THREAT)
	assert_eq(heard[&"footstep_dirt"].kind, Percept.Kind.PRESENCE)
	assert_almost_eq(heard[&"footstep_dirt"].certainty, 0.4, EXACT)
	assert_eq(heard[&"ashmaw_howl"].kind, Percept.Kind.CALL, "a packmate's call")
	assert_almost_eq(heard[&"ashmaw_howl"].certainty, 0.6, EXACT)
	assert_eq(_hearing.rays_cast, 4, "what is not listened to costs no ray")


func test_each_kind_of_monster_listens_by_its_own_rules() -> void:
	var ashmaw: Perception = await _listener()
	var unmoved: MonsterArchetype = _listening[0].archetype.duplicate()
	unmoved.perception = unmoved.perception.duplicate()
	unmoved.perception.ignore_prefixes = PackedStringArray(["rifle_"])
	var other: Monster = _monster(unmoved, STAND_AT + Vector3(3.0, 0.0, 0.0))
	_listening.append(other)
	var last: Perception = await _listener(STAND_AT + Vector3(-3.0, 0.0, 0.0))
	Sounds.make(RIFLE, _from_head(ashmaw, 20.0))
	assert_eq((await _heard(ashmaw)).size(), 1)
	assert_eq(_perception(other).take_percepts().size(), 0, "to it, that is nothing")
	assert_eq(last.take_percepts().size(), 1, "whichever comes first")


func test_a_howl_is_heard_by_the_others_and_not_by_the_howler() -> void:
	var howler: Perception = await _listener()
	var packmate: Perception = await _listener(STAND_AT + Vector3(4.0, 0.0, 0.0))
	Sounds.make(HOWL, WorldOrigin.to_world(howler.head_position()))
	assert_eq(await _heard(howler), [] as Array[Percept], "its own howl")
	var heard: Array[Percept] = packmate.take_percepts()
	assert_eq(heard.size(), 1, "the packmate hears it")
	if heard.size() == 1:
		assert_eq(heard[0].kind, Percept.Kind.CALL)


func test_a_sound_too_far_to_hear_is_dropped_before_any_ray() -> void:
	var perception: Perception = await _listener()
	Sounds.make(STEP_DIRT, _from_head(perception, 19.5, 0.0))
	assert_eq((await _heard(perception)).size(), 1, "19.6 m in the open")
	assert_eq(_hearing.rays_cast, 1)
	Sounds.make(STEP_DIRT, _from_head(perception, 19.7, 0.0))
	Sounds.make(STEP_DIRT, _from_head(perception, 10.0, 90.0), 0.5)
	assert_eq(_hearing.waiting_count(), 0, "culled as made")
	assert_true((await _heard(perception)).is_empty(), "too far, or too quiet for 10 m")
	assert_eq(_hearing.rays_cast, 1, "no ray for either")


func test_through_cover_a_sound_carries_0_45_as_far() -> void:
	var perception: Perception = await _listener()
	var head: Vector3 = WorldOrigin.to_world(perception.head_position())
	var ahead: Vector3 = perception.sight.look_direction()
	_wall(head + ahead * 6.0, Vector3(8.0, 6.0, 0.5))
	await wait_physics_frames(1)
	Sounds.make(_test_sound(&"test_near_cover"), _from_head(perception, 12.0, 0.0))
	Sounds.make(_test_sound(&"test_far_cover"), _from_head(perception, 13.5, 10.0))
	Sounds.make(_test_sound(&"test_in_the_open"), _from_head(perception, 13.5, 180.0))
	var ids: PackedStringArray = _ids(await _heard(perception))
	assert_eq(ids, PackedStringArray(["test_in_the_open", "test_near_cover"]))
	assert_eq(_hearing.rays_cast, 3, "one ray each, no second for the muffled")


func test_a_bump_beside_a_step_does_not_hide_it_but_a_low_wall_does() -> void:
	var perception: Perception = await _listener()
	var head: Vector3 = WorldOrigin.to_world(perception.head_position())
	var ahead: Vector3 = perception.sight.look_direction()
	var right: Vector3 = ahead.rotated(Vector3.UP, -PI * 0.5)
	var bump_at: Vector3 = Vector3(head.x, 0.0, head.z) + ahead * 13.0
	var wall_at: Vector3 = Vector3(head.x, 0.0, head.z) + right * 13.0
	_wall(bump_at.move_toward(head, 0.6), Vector3(0.4, 0.3, 0.4))
	_wall(wall_at.move_toward(head, 0.6), Vector3(0.4, 1.6, 0.4))
	await wait_physics_frames(1)
	Sounds.make(_test_sound(&"test_past_a_bump"), bump_at)
	Sounds.make(_test_sound(&"test_past_a_wall"), wall_at)
	assert_eq(_ids(await _heard(perception)), PackedStringArray(["test_past_a_bump"]))
	assert_eq(_hearing.rays_cast, 2)


func test_at_most_24_rays_a_tick_and_the_oldest_waiting_drop() -> void:
	var perception: Perception = await _listener()
	for index: int in BUDGET + 6:
		var sound: SoundSet = _test_sound(StringName("test_noise_%02d" % index))
		Sounds.make(sound, _from_head(perception, 8.0, index * 12.0))
	assert_eq(_hearing.waiting_count(), BUDGET)
	assert_eq(_hearing.dropped, 6)
	var ids: PackedStringArray = _ids(await _heard(perception))
	assert_eq(_hearing.rays_cast, BUDGET)
	assert_eq(ids.size(), BUDGET)
	for index: int in mini(ids.size(), BUDGET):
		assert_eq(ids[index], "test_noise_%02d" % (index + 6), "the newest kept")


func test_the_ray_budget_is_shared_by_every_monster_listened_for() -> void:
	var first: Perception = await _listener()
	var second: Perception = await _listener(STAND_AT + Vector3(3.0, 0.0, 0.0))
	for index: int in 15:
		var sound: SoundSet = _test_sound(StringName("test_noise_%02d" % index))
		Sounds.make(sound, _from_head(first, 6.0, index * 24.0))
	assert_eq(_hearing.waiting_count(), BUDGET)
	assert_eq(_hearing.dropped, 6, "the first three sounds, for both")
	var heard: int = (await _heard(first)).size() + second.take_percepts().size()
	assert_eq(heard, BUDGET)
	assert_eq(_hearing.rays_cast, BUDGET)


func test_one_sound_repeated_close_by_is_heard_once_by_each_monster() -> void:
	var first: Perception = await _listener()
	var second: Perception = await _listener(STAND_AT + Vector3(3.0, 0.0, 0.0))
	var at: Vector3 = _from_head(first, 20.0, 0.0)
	Sounds.make(RIFLE, at)
	Sounds.make(RIFLE, at + Vector3(1.0, 0.0, 0.0))
	assert_eq((await _heard(first)).size(), 1, "a burst within 3 m and 0.25 s")
	assert_eq(second.take_percepts().size(), 1, "each monster hears it once")
	assert_eq(_hearing.rays_cast, 2)
	Sounds.make(RIFLE, at + Vector3(4.0, 0.0, 0.0))
	assert_eq((await _heard(first)).size(), 1, "4 m off is another shot")
	await wait_physics_frames(_ticks(0.3))
	second.take_percepts()
	Sounds.make(RIFLE, at)
	assert_eq((await _heard(first)).size(), 1, "the same place 0.3 s on")


func test_sounds_are_misplaced_within_2_m_or_8_percent_by_the_monsters_own_ear() -> void:
	var perception: Perception = await _listener()
	var expected: NoiseEar = NoiseEar.new(perception.monster.get_target_id())
	for distance: float in [10.0, 60.0]:
		var made: Array[Vector3] = []
		for index: int in 12:
			made.append(_from_head(perception, distance, index * 30.0))
			Sounds.make(RIFLE, made[index])
		var heard: Array[Percept] = await _heard(perception)
		assert_eq(heard.size(), made.size())
		var offsets: Array[Vector3] = []
		offsets.resize(made.size())
		for percept: Percept in heard:
			var index: int = _nearest(made, percept.position)
			offsets[index] = percept.position - made[index]
		var limit: float = maxf(2.0, 0.08 * distance)
		var furthest: float = 0.0
		for index: int in made.size():
			furthest = maxf(furthest, offsets[index].length())
			assert_lte(offsets[index].length(), limit + EXACT, "within %.1f m" % limit)
			var head: Vector3 = WorldOrigin.to_world(perception.head_position())
			var away: float = head.distance_to(made[index])
			var off: Vector3 = expected.misplacement(away, perception.settings)
			assert_almost_eq(offsets[index].distance_to(off), 0.0, EXACT, "seeded by its id")
		assert_gt(furthest, 0.5 * limit, "spread over the disc at %.0f m" % distance)
		await wait_physics_frames(_ticks(0.3))


func test_who_made_a_sound_makes_no_difference() -> void:
	var perception: Perception = await _listener()
	var at: Vector3 = _from_head(perception, 25.0, 30.0)
	Sounds.make(RIFLE, at, 1.0, 0)
	var by_nobody: Array[Percept] = await _heard(perception)
	perception.ear = NoiseEar.new(perception.monster.get_target_id())
	Sounds.make(RIFLE, at, 1.0, 3)
	var by_a_player: Array[Percept] = await _heard(perception)
	assert_eq(by_nobody.size(), 1)
	assert_eq(by_a_player.size(), 1)
	assert_eq(by_a_player[0].position, by_nobody[0].position)
	assert_eq(by_a_player[0].kind, by_nobody[0].kind)
	assert_eq(by_a_player[0].certainty, by_nobody[0].certainty)
	var text: String = FileAccess.get_file_as_string(HEARING_SCRIPT)
	assert_eq(text.count("maker_peer_id"), text.count("_maker_peer_id: int"), "never read")


func test_only_the_hosts_living_monsters_hear() -> void:
	var living: Perception = await _listener()
	var dead: Perception = await _listener(STAND_AT + Vector3(3.0, 0.0, 0.0))
	var copy: Perception = await _listener(STAND_AT + Vector3(-3.0, 0.0, 0.0))
	dead.monster.damageable.set_health(0.0)
	copy.monster.is_replica = true
	Sounds.make(RIFLE, _from_head(living, 20.0, 0.0))
	assert_eq((await _heard(living)).size(), 1)
	assert_true(dead.take_percepts().is_empty(), "the dead hear nothing")
	assert_true(copy.take_percepts().is_empty(), "nor does a client's copy")
	assert_eq(_hearing.rays_cast, 1)
	copy.monster.is_replica = false


## The sound set ids of `percepts`, sorted.
func _ids(percepts: Array[Percept]) -> PackedStringArray:
	var ids: PackedStringArray = []
	for percept: Percept in percepts:
		ids.append(String(percept.sound_id))
	ids.sort()
	return ids


func _nearest(points: Array[Vector3], to: Vector3) -> int:
	var best: int = 0
	for index: int in points.size():
		if points[index].distance_to(to) < points[best].distance_to(to):
			best = index
	return best
