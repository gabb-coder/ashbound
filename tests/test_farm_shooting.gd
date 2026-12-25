extends AcreCase
## Shots among Cold Acre's blind fetchers: they come at whoever fires and not
## at the bullet holes, through the house's doorway without standing in each
## other's way, and do not stand about at the edge of their map to be shot.

const SHOT: SoundSet = preload("res://src/audio/sets/rifle_fire.tres")
const HOLE: SoundSet = preload("res://src/audio/sets/impact_stone.tres")
const DOORWAY: Vector2 = Vector2(8.6, -6)
const BEYOND_THE_MAP: Vector2 = Vector2(122, -5)
const BEHIND_THE_BOX: Array[Vector2] = [
	Vector2(84, -5), Vector2(88, -5), Vector2(100, -5), Vector2(112, -5), Vector2(118, -5),
	Vector2(115, -5), Vector2(116, -5), Vector2(115, 63), Vector2(4, -116),
]
## On the way down from the fifth man, and how long after shots there the yard
## may be without them, s.
const ON_THE_WAY_DOWN: Vector2 = Vector2(110, 60)
const BACK_WITHIN: float = 80.0
const YARD_REACH: float = 40.0
## Aimed fire: for so long, s, a round every so many ticks, thirty of them
## between reloads, half of which hit at so many metres.
const AIMED_FOR: float = 60.0
const ROUND_TICKS: int = 12
const MAGAZINE_SECONDS: float = 6.0
const RELOAD_SECONDS: float = 1.8
const HALF_HIT_AT: float = 40.0
const EYES: float = 1.62
const CHEST: float = 0.72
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
	assert_gt(_off_map(BEYOND_THE_MAP), 4.0, "out there is none of it")
	var nearest: Dictionary[int, float] = {}
	var turned_to_it: Dictionary[int, bool] = {}
	for shot: int in roundi(45.0 / SHOT_EVERY):
		_fire(BEYOND_THE_MAP)
		for tick: int in roundi(SHOT_EVERY * 60.0):
			await get_tree().physics_frame
			for monster: Monster in pack:
				var number: int = monster.roster_number
				nearest[number] = minf(nearest.get(number, INF), offset_of(monster).distance_to(BEYOND_THE_MAP))
				if monster.state == Id.INVESTIGATE:
					turned_to_it[number] = true
	assert_eq(turned_to_it.size(), 3, "they do hear it")
	for number: int in nearest:
		assert_gt(nearest[number], 60.0, "%d comes to be shot at the edge" % number)


## A few shots on the way down bring them out to look; finding nobody, they do
## not leave the yard empty for whoever comes to it next.
func test_drawn_out_by_shots_and_finding_nobody_they_run_home() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	for shot: int in 3:
		_fire(ON_THE_WAY_DOWN)
		await pass_time(1.0)
	var is_out: Callable = func(m: Monster) -> bool: return offset_of(m).length() > YARD_REACH
	assert_true(await until(func() -> bool: return pack.any(is_out), 20.0), "they come to look")
	assert_true(
		await until(func() -> bool: return not pack.any(is_out), BACK_WITHIN), "and are back in time")


## How far `offset` is from the ground they can walk, across the ground, m.
func _off_map(offset: Vector2) -> float:
	var at: Vector3 = ground_at(offset)
	var ground: Vector3 = farm.baker.closest_point(at)
	return Vector2(ground.x - at.x, ground.z - at.z).length()


## Behind the supply box and further back, with a line of fire to the yard:
## whoever stays there and beats one of them has been bitten for it.
func test_nobody_beats_them_from_behind_the_box_without_being_bitten() -> void:
	for from: Vector2 in BEHIND_THE_BOX:
		await _shoot_from(from)


func _shoot_from(from: Vector2) -> void:
	set_fast(false)
	Combat.player_health.reset()
	var pack: Array[Monster] = await all_stand()
	var player: Player = person(from)
	set_fast(true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var whole: float = Combat.player_health.get_health(LOCAL)
	var is_bitten: bool = false
	var beaten: int = 0
	for tick: int in roundi(AIMED_FOR * 60.0):
		var is_loaded: bool = fmod(tick / 60.0, MAGAZINE_SECONDS + RELOAD_SECONDS) < MAGAZINE_SECONDS
		if tick % ROUND_TICKS == 0 and is_loaded:
			_aim_at_nearest(player, from, pack, rng)
		await get_tree().physics_frame
		is_bitten = is_bitten or Combat.player_health.get_health(LOCAL) < whole
		beaten = pack.filter(func(m: Monster) -> bool:
			return not is_instance_valid(m) or m.has_given_up() or not m.damageable.is_alive()).size()
		if is_bitten:
			break
	gut.p("From %s: bitten %s, %d beaten by then" % [from, is_bitten, beaten])
	assert_true(is_bitten or beaten == 0, "%d beaten from %s and never bitten" % [beaten, from])
	player.free()
	animals.send_home_all()
	status = {}
	await pass_time(0.5)


## One round at the nearest in the open, which hits the less often the further
## off it is; the first is only a noise if there is none.
func _aim_at_nearest(
	player: Player, from: Vector2, pack: Array[Monster], rng: RandomNumberGenerator
) -> void:
	var eye: Vector3 = player.global_position + Vector3.UP * EYES
	var foe: Monster = null
	for monster: Monster in pack:
		if monster.has_given_up() or not monster.damageable.is_alive():
			continue
		var chest: Vector3 = WorldOrigin.to_local(monster.get_world_position() + Vector3.UP * CHEST)
		if WorldRay.is_blocked(player.get_world_3d().direct_space_state, eye, chest):
			continue
		if foe == null or offset_of(monster).distance_to(from) < offset_of(foe).distance_to(from):
			foe = monster
	_fire(from)
	if foe == null:
		return
	var far: float = offset_of(foe).distance_to(from)
	if rng.randf() < clampf(HALF_HIT_AT * 0.5 / far, 0.05, 0.9):
		var way: Vector3 = WorldOrigin.to_local(foe.get_world_position()) - player.global_position
		Combat.damage_target(foe.get_target_id(), 20.0, &"body", LOCAL, way.normalized())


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
