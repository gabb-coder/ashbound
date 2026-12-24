extends SightCase
## What a monster sees, on the host (offline here), from players drawn on
## the real player scene: how fast it notices them (the worked examples),
## what hides them, whom it ignores, and that the AI reads a player's
## position and health only as its senses had them. Hits, memory and the
## host check are in test_perception_hits.gd; the sums in test_awareness.gd.

const OTHER: int = 2
const THIRD: int = 3
## The worked examples' distance, m, and a periphery angle, degrees.
const EXAMPLE_DISTANCE: float = 14.0
const PERIPHERY: float = 50.0
## How fast the worked examples' walker walks, m/s.
const WALK: Vector3 = Vector3(4.0, 0.0, 0.0)
## The worked examples: spotted, and suspicious, s.
const SPOTTED_SECONDS: float = 0.66
const SPOTTED_SLACK: float = 0.1
const SUSPICIOUS_SECONDS: float = 2.2
const SUSPICIOUS_SLACK: float = 0.3
## How long a test watches before it gives up, s.
const WATCH_SECONDS: float = 3.0
## Where awareness ratios may differ: float rounding.
const RATIO: float = 0.001
## A distance where nobody saturates in a few looks, m, and how many looks.
const FAR: float = 20.0
const LOOKS: int = 3
## A wall's height that hides a standing player's chest but not its eyes
## halfway along 14 m, m.
const LOW_WALL: float = 1.15
## The scripts that must never read where a player is except through the
## senses: the AI's own, the brain's and its states', wherever they live.
const AI_DIR: String = "res://src/enemies/ai/"
const AI_SCRIPTS: PackedStringArray = [
	"res://src/enemies/ai/perception.gd", "res://src/enemies/ai/hearing.gd",
	"res://src/enemies/ai/sight.gd", "res://src/enemies/ai/awareness.gd",
	"res://src/enemies/ai/percept.gd", "res://src/enemies/ai/player_memory.gd",
	"res://src/enemies/ai/perception_memory.gd", "res://src/enemies/ai/noise_rules.gd",
	"res://src/enemies/ai/noise_ear.gd", "res://src/enemies/ai/monster_brain.gd",
	"res://src/enemies/ai/pack_coordinator.gd", "res://src/enemies/monster_brain.gd",
	"res://src/enemies/pack_coordinator.gd", "res://src/enemies/ai/leads.gd",
	"res://src/enemies/ai/monster_steering.gd", "res://src/enemies/ai/path_follower.gd",
	"res://src/enemies/ai/pack_minds.gd", "res://src/enemies/ai/attack_reach.gd",
]
const STATES_DIR: String = "res://src/enemies/ai/states/"
const FORBIDDEN: PackedStringArray = ["GameState.", "get_player_position"]
## Never in the mind (brain, states, leads, tokens): health is as it was seen.
const MIND_SCRIPTS: PackedStringArray = ["monster_brain.gd", "leads.gd", "pack_tokens.gd"]
const HEALTH_READS: PackedStringArray = ["PlayerHealth", "player_health", "is_protected("]


func test_a_walker_in_focus_at_14_m_is_spotted_in_about_0_66_s() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	var feet: Vector3 = _feet_for(perception, EXAMPLE_DISTANCE, 0.0)
	_player(OTHER, feet, STAND, WALK)
	var frames: int = await _frames_until(
		func() -> bool: return _spotted(perception, OTHER), _ticks(WATCH_SECONDS)
	)
	gut.p("Spotted after %.3f s (%d looks)" % [_seconds(frames), perception.sight.looks])
	assert_almost_eq(_seconds(frames), SPOTTED_SECONDS, SPOTTED_SLACK)
	var memory: PlayerMemory = perception.memory_of(OTHER)
	assert_eq(perception.spotted_peers(), [OTHER] as Array[int])
	assert_almost_eq(memory.seen_position.distance_to(feet), 0.0, 0.001, "canonical feet")
	assert_eq(memory.seen_velocity, WALK)


func test_a_still_crouched_player_in_the_periphery_at_14_m_is_suspicious_after_2_2_s() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, EXAMPLE_DISTANCE, PERIPHERY, CROUCH), CROUCH)
	var frames: int = await _frames_until(
		func() -> bool: return _awareness(perception, OTHER) >= 0.35, _ticks(WATCH_SECONDS)
	)
	gut.p("Suspicious after %.3f s" % _seconds(frames))
	assert_almost_eq(_seconds(frames), SUSPICIOUS_SECONDS, SUSPICIOUS_SLACK)
	assert_false(_spotted(perception, OTHER), "spotted only after 6.2 s")


func test_a_wall_hides_a_player_at_two_rays_a_look() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	var feet: Vector3 = _feet_for(perception, 10.0, 0.0)
	_wall(monster.get_world_position().lerp(feet, 0.5), Vector3(6.0, 4.0, 6.0))
	_player(OTHER, feet)
	await wait_physics_frames(1)
	var rays: int = perception.rays_cast()
	var looks: int = perception.sight.looks
	await wait_physics_frames(_ticks(0.5))
	assert_null(perception.memory_of(OTHER), "never seen")
	assert_gt(perception.sight.looks, looks)
	assert_eq(perception.rays_cast() - rays, 2 * (perception.sight.looks - looks), "chest, eyes")


## Its head reaches a metre past its body: nose to a wall it is through it.
func test_a_head_that_is_through_a_wall_sees_nobody_behind_it() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	var trunk: Vector3 = monster.get_world_position()
	var head: Vector3 = WorldOrigin.to_world(perception.head_position())
	var in_it: Vector3 = Vector3(trunk.lerp(head, 0.8).x, trunk.y + 1.0, trunk.lerp(head, 0.8).z)
	_wall(in_it, Vector3(0.45, 2.0, 0.45))
	_player(OTHER, _feet_for(perception, 3.0, 0.0))
	await wait_physics_frames(_ticks(0.5))
	assert_null(perception.memory_of(OTHER))


func test_a_low_wall_hides_the_chest_but_not_the_eyes() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	var feet: Vector3 = _feet_for(perception, 14.0, 0.0)
	var halfway: Vector3 = WorldOrigin.to_world(perception.head_position()).lerp(feet, 0.5)
	# Its top is over the eye-to-chest line there (1.03 m) and under the
	# line to the player's eyes (1.29 m).
	_wall(Vector3(halfway.x, STAND_AT.y + LOW_WALL / 2.0, halfway.z), Vector3(6.0, LOW_WALL, 0.5))
	_player(OTHER, feet)
	await wait_physics_frames(1)
	var rays: int = perception.rays_cast()
	var looks: int = perception.sight.looks
	await wait_physics_frames(_ticks(0.3))
	assert_gt(_awareness(perception, OTHER), 0.0, "seen by its eyes")
	assert_eq(perception.rays_cast() - rays, 3 * (perception.sight.looks - looks))


## One to the player, and one that its head is on its own side of the walls.
func test_a_player_in_the_open_costs_two_rays_a_look() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, 10.0, 0.0))
	await wait_physics_frames(1)
	var rays: int = perception.rays_cast()
	var looks: int = perception.sight.looks
	await wait_physics_frames(_ticks(0.3))
	assert_gt(perception.sight.looks, looks)
	assert_eq(perception.rays_cast() - rays, 2 * (perception.sight.looks - looks))


func test_players_out_of_range_or_out_of_the_cone_cost_no_ray() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, 29.0, 0.0))
	_player(THIRD, _feet_for(perception, 10.0, 80.0))
	# Beside it: outside the 70 degree cone, inside the near 110.
	var near: Player = _player(4, _feet_for(perception, 4.0, 100.0))
	await wait_physics_frames(1)
	var rays: int = perception.rays_cast()
	var looks: int = perception.sight.looks
	await wait_physics_frames(_ticks(0.5))
	assert_null(perception.memory_of(OTHER), "beyond 28 m")
	assert_null(perception.memory_of(THIRD), "outside the cone")
	assert_gt(_awareness(perception, near.get_multiplayer_authority()), 0.0, "near cone")
	assert_eq(perception.rays_cast() - rays, 2 * (perception.sight.looks - looks), "only the near one")


func test_dead_players_are_not_looked_at_and_are_forgotten() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, 6.0, 0.0))
	await wait_physics_frames(_ticks(0.3))
	assert_not_null(perception.memory_of(OTHER), "seen while alive")
	_set_condition(OTHER, PlayerCondition.Kind.DEAD)
	await wait_physics_frames(_ticks(0.15))
	var rays: int = perception.rays_cast()
	await wait_physics_frames(_ticks(0.5))
	assert_null(perception.memory_of(OTHER), "forgotten")
	assert_eq(perception.rays_cast(), rays, "no ray for the dead")
	_set_condition(OTHER, PlayerCondition.Kind.DOWNED)
	await wait_physics_frames(_ticks(0.3))
	var memory: PlayerMemory = perception.memory_of(OTHER)
	assert_not_null(memory, "a downed player is seen")
	assert_eq(memory.seen_condition, PlayerCondition.Kind.DOWNED)


func test_stance_and_motion_scale_how_fast_it_notices() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	var cases: Array[Array] = [
		[10, STAND, Vector3.ZERO, -20.0], [11, CROUCH, Vector3.ZERO, -10.0],
		[12, DOWNED, Vector3.ZERO, 0.0], [13, STAND, WALK, 10.0],
		[14, SPRINT, Vector3(6.0, 0.0, 0.0), 20.0],
	]
	for entry: Array in cases:
		_player(entry[0], _feet_for(perception, FAR, entry[3], entry[1]), entry[1], entry[2])
	var looks: int = perception.sight.looks
	await _frames_until(func() -> bool: return perception.sight.looks >= looks + LOOKS, 60)
	var still: float = _awareness(perception, 10)
	assert_gt(still, 0.0)
	assert_almost_eq(_awareness(perception, 11) / still, 0.6, RATIO, "crouched")
	assert_almost_eq(_awareness(perception, 12) / still, 0.3, RATIO, "downed")
	assert_almost_eq(_awareness(perception, 13) / still, 2.0, RATIO, "walking at 4 m/s")
	assert_almost_eq(_awareness(perception, 14) / still, 2.6, RATIO, "sprinting")
	assert_lt(_awareness(perception, 14), 1.0, "nobody spotted yet")


func test_looks_come_ten_times_a_second_on_ticks_spread_by_id() -> void:
	var first: Perception = _perception(_monster())
	var second: Perception = _perception(_monster(null, STAND_AT + Vector3(4.0, 0.0, 0.0)))
	await wait_physics_frames(SETTLE_FRAMES)
	var by_first: Array[int] = []
	var by_second: Array[int] = []
	for frame: int in 2 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		by_first.append(first.sight.looks)
		by_second.append(second.sight.looks)
	var first_ticks: Array[int] = _changes(by_first)
	var second_ticks: Array[int] = _changes(by_second)
	assert_between(first_ticks.size(), 19, 20, "10 Hz over two seconds")
	assert_between(second_ticks.size(), 19, 20)
	for index: int in first_ticks.size() - 1:
		assert_eq(first_ticks[index + 1] - first_ticks[index], 6, "every 6th tick at 60 Hz")
	for tick: int in first_ticks:
		assert_false(second_ticks.has(tick), "packmates look on different ticks")


func test_the_ai_reads_no_player_positions_but_through_its_senses() -> void:
	var paths: PackedStringArray = AI_SCRIPTS.duplicate()
	var states: DirAccess = DirAccess.open(STATES_DIR)
	if states != null:
		for file: String in states.get_files():
			if file.ends_with(".gd"):
				paths.append(STATES_DIR + file)
	var scanned: PackedStringArray = []
	for path: String in paths:
		if not FileAccess.file_exists(path):
			continue
		scanned.append(path.trim_prefix(AI_DIR))
		var text: String = FileAccess.get_file_as_string(path)
		for word: String in FORBIDDEN:
			assert_false(text.contains(word), "%s reads %s" % [path, word])
	gut.p("Scanned for player positions: %s" % ", ".join(scanned))
	assert_true(scanned.has("perception.gd") and scanned.has("hearing.gd"), "the senses")
	assert_true(scanned.has("monster_brain.gd") and scanned.has("states/hunt_state.gd"), "the mind")


## The indices at which `counts` went up.
func _changes(counts: Array[int]) -> Array[int]:
	var at: Array[int] = []
	for index: int in range(1, counts.size()):
		if counts[index] > counts[index - 1]:
			at.append(index)
	return at


func _awareness(perception: Perception, peer: int) -> float:
	var memory: PlayerMemory = perception.memory_of(peer)
	return memory.awareness if memory != null else 0.0


func _spotted(perception: Perception, peer: int) -> bool:
	var memory: PlayerMemory = perception.memory_of(peer)
	return memory != null and memory.spotted


func test_the_mind_reads_no_player_health_but_what_it_saw() -> void:
	var paths: PackedStringArray = []
	for file: String in Array(MIND_SCRIPTS) + Array(DirAccess.get_files_at(STATES_DIR)):
		if file.ends_with(".gd"):
			paths.append((AI_DIR if MIND_SCRIPTS.has(file) else STATES_DIR) + file)
	for path: String in paths:
		var text: String = FileAccess.get_file_as_string(path)
		assert_false(text.is_empty(), "%s was read" % path)
		for word: String in HEALTH_READS:
			assert_false(text.contains(word), "%s reads %s" % [path, word])
