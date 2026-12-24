extends AcreCase
## Shots among Cold Acre's blind fetchers: they come at whoever fires and not
## at the bullet holes, through the house's doorway without standing in each
## other's way, and do not stand about at the edge of their map to be shot.

const SHOT: SoundSet = preload("res://src/audio/sets/rifle_fire.tres")
const HOLE: SoundSet = preload("res://src/audio/sets/impact_stone.tres")
const DOORWAY: Vector2 = Vector2(8.6, -6)
const BEYOND_THE_MAP: Vector2 = Vector2(90, -5)
const DIRECTION: Resource = preload("res://src/story/content/ch2/direction.tres")
const WIND: StringName = &"wind"
const MUZZLE: float = 1.5
const SHOT_EVERY: float = 0.5
## Where the rounds that miss land, from the shooter, and how many ticks after
## the shot.
const ASIDE: Vector2 = Vector2(-8, 10)
const HOLE_TICKS: int = 3
## In the house: the back room, and beside its opening.
const BACK_ROOM: Array[Vector2] = [Vector2(18.0, -7.2), Vector2(16.7, -6.2)]


func _fire(from: Vector2) -> void:
	make(SHOT, from, MUZZLE)


func test_shots_bring_all_three_to_the_shooter_not_to_the_bullet_holes() -> void:
	var pack: Array[Monster] = await all_stand()
	var came: Dictionary[int, bool] = {}
	for shot: int in roundi(8.0 / SHOT_EVERY):
		_fire(DOORWAY)
		for tick: int in roundi(SHOT_EVERY * 60.0):
			await get_tree().physics_frame
			# He misses: the round goes into the yard's far wall, a moment later.
			if tick == HOLE_TICKS:
				make(HOLE, DOORWAY + ASIDE, 1.0)
			for monster: Monster in pack:
				if offset_of(monster).distance_to(DOORWAY) < 4.0:
					came[monster.roster_number] = true
	assert_eq(came.size(), 3, "within 4 m of him in 8 s: %s" % [came.keys()])


func test_shots_from_beyond_their_map_leave_none_standing_in_sight() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	var stood: Dictionary[int, float] = {}
	for shot: int in roundi(45.0 / SHOT_EVERY):
		_fire(BEYOND_THE_MAP)
		for tick: int in roundi(SHOT_EVERY * 60.0):
			await get_tree().physics_frame
			for monster: Monster in pack:
				if offset_of(monster).distance_to(BEYOND_THE_MAP) < 20.0:
					stood[monster.roster_number] = stood.get(monster.roster_number, 0.0) + 1.0 / 60.0
	for number: int in stood:
		assert_lt(stood[number], 10.0, "%d stood there" % number)
	assert_eq(stood.size(), 3, "they do come to see")
	var is_back: bool = await until(func() -> bool:
		return pack.all(func(m: Monster) -> bool: return offset_of(m).x < 30.0), 20.0)
	assert_true(is_back, "and go home")


## From rooms where the way in is one doorway, several times over.
func test_shots_in_the_house_do_not_jam_them_in_its_doorway() -> void:
	for round_: int in 3:
		for from: Vector2 in BACK_ROOM:
			await _see_them_in(from, round_)


func _see_them_in(from: Vector2, round_: int) -> void:
	set_fast(false)
	var pack: Array[Monster] = await all_stand()
	var player: Player = person(from)
	var first_windup: float = INF
	var stuck: float = 0.0
	var longest: float = 0.0
	set_fast(true)
	for tick: int in roundi(14.0 * 60.0):
		if tick % roundi(SHOT_EVERY * 60.0) == 0:
			_fire(from)
		await get_tree().physics_frame
		Combat.player_health.reset()
		var still: int = 0
		for monster: Monster in pack:
			if monster.state == Id.WINDUP:
				first_windup = minf(first_windup, tick / 60.0)
			var is_near: bool = offset_of(monster).distance_to(Vector2(8.2, -6.0)) < 2.5
			if is_near and monster.velocity.length() < 0.4:
				still += 1
		stuck = stuck + 1.0 / 60.0 if still > 1 else 0.0
		longest = maxf(longest, stuck)
		if first_windup < INF and tick > first_windup * 60.0 + 180.0:
			break
	assert_lt(longest, 3.0, "two still in the doorway, shots at %s, round %d" % [from, round_])
	assert_lt(first_windup, 12.0, "the first is at him in time (%s, round %d)" % [from, round_])
	player.free()
	animals.send_home_all()
	status = {}
	await pass_time(0.5)


## Beaten in the yard, called again by the wind with what health the chapter
## gives it back, it is worth a fight again, with one player to face.
func test_a_beaten_one_the_wind_calls_back_takes_a_few_rounds_again() -> void:
	set_fast(true)
	person(BARN + Vector2(0, 12))
	var pack: Array[Monster] = await all_stand()
	await pass_time(1.0)
	assert_gt(await _rounds_to_beat(pack[1]), 9, "not one burst")
	assert_true(await until(func() -> bool:
		return pack[1].state_aux == MonsterStateId.YIELD_LYING, 60.0), "it lies down")
	await pass_time(KIND.lie_down_seconds)
	var share: float = 0.0
	for cue: Resource in DIRECTION.get("packs"):
		if cue.get("cue") == WIND:
			share = cue.get("health_share")
	assert_gt(share, 0.0)
	animals.call_pack(0, ground_at(BARN), NUMBERS, share)
	assert_true(await until(func() -> bool:
		return animals.get_animal(8) != null and not animals.get_animal(8).has_given_up(), 6.0))
	assert_gte(await _rounds_to_beat(animals.get_animal(8)), 3, "body rounds, alone")


func _rounds_to_beat(monster: Monster) -> int:
	var rounds: int = 0
	while not monster.has_given_up() and monster.damageable.is_alive() and rounds < 60:
		Combat.damage_target(monster.get_target_id(), 20.0, &"body", LOCAL)
		rounds += 1
		await pass_time(0.1)
	return rounds
