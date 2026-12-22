extends BrainCase
## The host's monster brain, offline, on baked ground: a sound it hears is
## looked into, searched round and left for home; a player it spots is howled
## at, then hunted (a player it is only suspicious of is looked into first),
## and a packmate that spots them after the howl hunts at once; a point
## beyond its leash is looked into at the leash's edge, searched within it,
## and a hunt never drags it past it; and the pack roams round its den, the
## leader wandering with sniffing pauses, the rest following it. Who may do any of this (replicas, clients) and how the
## pack spaces itself are in test_monster_brain_roles.gd.

const ROAM: int = MonsterStateId.Id.ROAM
const INVESTIGATE: int = MonsterStateId.Id.INVESTIGATE
const SEARCH: int = MonsterStateId.Id.SEARCH
const HOWL: int = MonsterStateId.Id.HOWL
const HUNT: int = MonsterStateId.Id.HUNT
const PEER: int = 2
const HOWL_SOUND: SoundSet = preload("res://src/audio/sets/ashmaw_howl.tres")
const SETTLE: int = 4
const EXACT: float = 0.001
## A sound made this far off is heard misplaced by at most 2 m (8% of it is
## less), m.
const NOISE_DISTANCE: float = 8.0
const MISPLACED: float = 2.0
## Standing still: moved less than this, m.
const STILL: float = 0.05
## How a drawn walker moves, m/s, and how far off it stands, m.
const WALK: Vector3 = Vector3(4.0, 0.0, 0.0)
const WALKER_AHEAD: Vector3 = Vector3(1.5, 0.0, -10.0)
const PACKMATE_APART: Vector3 = Vector3(3.0, 0.0, 0.0)
## How long tests wait for a state, s.
const ALERT_SECONDS: float = 1.0
const WALK_SECONDS: float = 6.0
const SPOT_SECONDS: float = 3.0
## The leash test's leash and its sound, m.
const LEASH: float = 6.0
const BEYOND_LEASH: Vector3 = Vector3(0.0, 0.0, 16.0)
## The hunt-leash test: a short leash, a quarry it would close in on past
## it, m, and how long it watches the hunt, s.
const HUNT_LEASH: float = 2.0
const QUARRY_PAST_LEASH: Vector3 = Vector3(0.0, 0.0, -7.5)
const HUNT_WATCH: float = 2.5
## The roam test's pauses, s, wander radius, m, how long it watches, s,
## and where the follower is set down, m: too far for the leader to wander
## within follow_leader_max of it.
const SHORT_PAUSE: float = 0.3
const ROAM_RADIUS: float = 2.0
const ROAM_WATCH: float = 6.5
const FOLLOWER_AWAY: Vector3 = Vector3(10.0, 0.0, 0.0)
## Slack on a distance a moving body is checked against, m.
const SLACK: float = 0.5
## Long enough to brake from roam_speed to a stand, s.
const BRAKE_SECONDS: float = 0.25


func _tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second


func test_a_sound_is_looked_into_searched_round_and_left_for_home() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	assert_eq(monster.state, ROAM)
	assert_eq(monster.state_param.y, MonsterStateId.SNIFF_PAUSE, "it starts with a sniff")
	var noise: Vector3 = STAND_AT + Vector3(NOISE_DISTANCE, 0.0, 0.0)
	_presence(noise)
	assert_true(await _until_in(monster, INVESTIGATE, ALERT_SECONDS), "it looks into the sound")
	var looking: Array = _last(monster, INVESTIGATE)
	var point: Vector3 = looking[1]
	assert_lte(_flat(point - noise), MISPLACED + EXACT, "about where it was heard")
	assert_eq(looking[2], Percept.Kind.PRESENCE, "aux: what drew it")
	var noticed_at: Vector3 = monster.get_world_position()
	await wait_physics_frames(_ticks(NOTICE) - 2)
	assert_lt(_flat(monster.get_world_position() - noticed_at), STILL, "it stands to notice")
	assert_lt(monster.head_yaw, -0.5, "its head turned to the sound, on its right")
	assert_true(await _until_in(monster, SEARCH, WALK_SECONDS), "it searches round the point")
	var searching: Array = _last(monster, SEARCH)
	assert_eq(searching[1], point, "param: the point it searches round")
	var settings: BrainSettings = _brain(monster).settings
	var reach: float = monster.archetype.arrive_distance + settings.reach_point_distance
	assert_lte(_flat(monster.get_world_position() - point), reach, "it went there")
	assert_true(await _until_in(monster, ROAM, SEARCH_SECONDS + ALERT_SECONDS), "then roams")
	var back: Array = _last(monster, ROAM)
	assert_almost_eq(back[3] - searching[3], SEARCH_SECONDS, 2.0 * _tick(), "search_seconds")
	assert_eq(_changes(_states_of(monster)), [ROAM, INVESTIGATE, SEARCH, ROAM] as Array[int])


func test_spotted_it_howls_then_hunts_and_a_packmate_spotting_after_hunts_at_once() -> void:
	var first: Monster = _brainy()
	var second: Monster = _brainy(STAND_AT + PACKMATE_APART)
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	_player(PEER, STAND_AT + WALKER_AHEAD, STAND, WALK)
	var both: Callable = func() -> bool: return first.state == HUNT and second.state == HUNT
	await _frames_until(both, _ticks(SPOT_SECONDS))
	assert_true(both.call(), "both hunt")
	var howled: Array[Monster] = []
	for monster: Monster in [first, second]:
		if _states_of(monster).has(HOWL):
			howled.append(monster)
	assert_eq(howled.size(), 1, "the pack howls once")
	if howled.size() != 1:
		return
	var howler: Monster = howled[0]
	var other: Monster = second if howler == first else first
	# A walker that is not yet spotted makes it suspicious first: it may look
	# into it (INVESTIGATE) before it spots it.
	var howler_states: Array[int] = _changes(_states_of(howler))
	var other_states: Array[int] = _changes(_states_of(other))
	assert_eq(howler_states.slice(-2), [HOWL, HUNT] as Array[int], "%s" % [howler_states])
	assert_eq(other_states.back(), HUNT, "%s" % [other_states])
	assert_false(other_states.has(HOWL), "no howl of its own")
	for state: int in howler_states.slice(0, -2) + other_states.slice(0, -1):
		assert_true(state == ROAM or state == INVESTIGATE, "only alerted before")
	var howl: Array = _last(howler, HOWL)
	assert_eq([howl[1], howl[2]], [Vector3.ZERO, 0], "a howl's param and aux")
	var hunt: Array = _last(howler, HUNT)
	assert_almost_eq(hunt[3] - howl[3], HOWL_SECONDS, 2.0 * _tick(), "it howls howl_seconds")
	assert_eq(hunt[2], PEER, "aux: whom it hunts")
	assert_eq(_last(other, HUNT)[2], PEER)
	assert_gte(_last(other, HUNT)[3], howl[3], "it spotted them after the howl")


func test_another_packs_howl_is_looked_into() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	var from: Vector3 = STAND_AT + Vector3(NOISE_DISTANCE, 1.0, 0.0)
	Sounds.make(HOWL_SOUND, from)
	assert_true(await _until_in(monster, INVESTIGATE, ALERT_SECONDS), "it looks into the howl")
	var looking: Array = _last(monster, INVESTIGATE)
	assert_lte(_flat(looking[1] - from), MISPLACED + EXACT, "about where it was heard")
	assert_eq(looking[2], Percept.Kind.CALL, "aux: what drew it")


func test_a_point_beyond_the_leash_is_looked_into_at_its_edge() -> void:
	archetype.leash_radius = LEASH
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	var noise: Vector3 = STAND_AT + BEYOND_LEASH
	_presence(noise)
	assert_true(await _until_in(monster, INVESTIGATE, ALERT_SECONDS), "it looks into the sound")
	var point: Vector3 = _last(monster, INVESTIGATE)[1]
	assert_almost_eq(_flat(point - STAND_AT), LEASH, EXACT, "at the leash's edge")
	var off: float = rad_to_deg((point - STAND_AT).angle_to(noise - STAND_AT))
	var most: float = rad_to_deg(asin(MISPLACED / BEYOND_LEASH.length()))
	assert_lte(off, most + EXACT, "on the way to where it was heard")
	var farthest: float = 0.0
	var search_points: Array[Vector3] = []
	var limit: int = _ticks(WALK_SECONDS + SEARCH_SECONDS)
	for frame: int in limit:
		farthest = maxf(farthest, _flat(monster.get_world_position() - STAND_AT))
		var searching: SearchState = _brain(monster).current_state() as SearchState
		if searching != null and search_points.is_empty():
			search_points = searching.points().duplicate()
		if _changes(_states_of(monster)).size() >= 4:
			break
		await get_tree().physics_frame
	assert_eq(_changes(_states_of(monster)), [ROAM, INVESTIGATE, SEARCH, ROAM] as Array[int])
	assert_false(search_points.is_empty(), "it had points to search")
	for search_point: Vector3 in search_points:
		assert_lte(_flat(search_point - STAND_AT), LEASH + EXACT, "every search point in reach")
	var allowed: float = LEASH + monster.archetype.arrive_distance + SLACK
	assert_lte(farthest, allowed, "never far past the leash, searching too")
	gut.p("Furthest from home: %.2f m (leash %.1f m)" % [farthest, LEASH])


func test_a_hunt_never_drags_it_past_its_leash() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	# Facing away, near enough that it would close in to attack.
	_player(PEER, STAND_AT + QUARRY_PAST_LEASH, STAND, WALK)
	assert_true(await _until_in(monster, HUNT, SPOT_SECONDS), "it hunts")
	# Only now: it would not take up a hunt it cannot finish on its leash.
	archetype.leash_radius = HUNT_LEASH
	var farthest: float = 0.0
	for frame: int in _ticks(HUNT_WATCH):
		farthest = maxf(farthest, _flat(monster.get_world_position() - STAND_AT))
		await get_tree().physics_frame
	assert_eq(monster.state, HUNT, "still hunting")
	gut.p("Furthest from home while hunting: %.2f m (leash %.1f m)" % [farthest, HUNT_LEASH])
	assert_lte(farthest, HUNT_LEASH + monster.archetype.arrive_distance + SLACK, "on its leash")


func test_a_player_it_could_not_get_at_on_its_leash_is_not_hunted() -> void:
	archetype.leash_radius = HUNT_LEASH
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	_player(PEER, STAND_AT + QUARRY_PAST_LEASH, STAND, WALK)
	await wait_physics_frames(_ticks(SPOT_SECONDS))
	assert_not_null(_brain(monster).perception.memory_of(PEER), "it sees them")
	assert_false(_states_of(monster).has(HUNT) or _states_of(monster).has(HOWL), "and stays")


func test_the_leader_wanders_with_sniffing_pauses_and_the_pack_follows_it() -> void:
	archetype.roam_pause_min = SHORT_PAUSE
	archetype.roam_pause_max = SHORT_PAUSE
	archetype.roam_radius = ROAM_RADIUS
	var leader: Monster = _brainy()
	var follower: Monster = _brainy(STAND_AT + FOLLOWER_AWAY)
	assert_true(await _until_baked(), "the ground is baked")
	var sniffs: Array[float] = []
	var goal_farthest: float = 0.0
	var leader_farthest: float = 0.0
	var sniffing_still: bool = true
	var was: float = NAN
	for frame: int in _ticks(ROAM_WATCH):
		await get_tree().physics_frame
		var sniff: float = leader.state_param.y
		if sniff != was:
			sniffs.append(sniff)
			was = sniff
		leader_farthest = maxf(leader_farthest, _flat(leader.get_world_position() - STAND_AT))
		var roaming: RoamState = _brain(leader).current_state() as RoamState
		if roaming != null and roaming.goal().is_finite():
			goal_farthest = maxf(goal_farthest, _flat(roaming.goal() - STAND_AT))
		var paused_for: float = Combat.lag_compensation.pose_stamp() - leader.state_started_at
		if sniff == MonsterStateId.SNIFF_PAUSE and paused_for > BRAKE_SECONDS:
			sniffing_still = sniffing_still and _flat(leader.velocity) < STILL
	var apart: float = _flat(follower.get_world_position() - leader.get_world_position())
	gut.p("Leader furthest from home %.2f m; follower %.2f m from it at the end" % [
		leader_farthest, apart
	])
	assert_eq([leader.state, follower.state], [ROAM, ROAM], "still roaming")
	assert_gte(sniffs.size(), 4, "pauses and walks, told to every peer: %s" % [sniffs])
	assert_eq(sniffs[0], MonsterStateId.SNIFF_PAUSE, "first a sniff")
	assert_true(sniffing_still, "it stands while it sniffs")
	assert_gt(goal_farthest, 0.0, "it set off for somewhere")
	assert_lte(goal_farthest, ROAM_RADIUS + EXACT, "every wander within roam_radius of home")
	assert_lte(leader_farthest, ROAM_RADIUS + leader.archetype.arrive_distance + SLACK, "round home")
	var allowed: float = follower.archetype.follow_leader_max + SLACK
	assert_lte(apart, allowed, "the packmate set down far off came after its leader")


## `states` with repeats in a row taken out.
func _changes(states: Array[int]) -> Array[int]:
	var changes: Array[int] = []
	for state: int in states:
		if changes.is_empty() or changes.back() != state:
			changes.append(state)
	return changes
