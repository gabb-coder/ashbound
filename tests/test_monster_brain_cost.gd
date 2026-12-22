extends BrainCase
## The AI cost probe: 24 monsters in six dens of four on baked ground. It
## prints, and holds to the design's budget, the mean time the host spends
## on the monsters' minds per physics tick: MonsterBrain.think_usec, which
## every part adds its own time to as it runs (each brain, the bodies' own
## moves through Monster.drive and travel left out; its Perception's
## sensing; the Hearing, as sounds are made and as it casts; the packs'
## minds and coordinators; the bite judge). Sensing's share and the bodies'
## cost are printed beside it.
##
## The budgeted case is the design's: Perception and Hearing at work, with a
## player in view of one den, whose steps and shots every monster may hear.
## A heavier one, four players among the dens and most of the monsters
## hunting, is printed too; it is held only to REGRESSION_MS and marked
## pending while over the budget, so the overrun shows on every run. Both
## measure the CPU that runs the suite: a debug build, in a VM whose speed
## drifts by about a tenth from run to run. They say nothing of a GPU. Other
## work on the machine only ever adds to a measurement, so one over the
## budget is taken again, up to ATTEMPTS in all, and the lowest is held to
## it; a machine kept busy throughout still fails.

const MONSTERS: int = 24
const PER_DEN: int = 4
const COLUMNS: int = 6
## How far apart the monsters stand across and down the slab, m.
const SPACING: Vector2 = Vector2(9.0, 12.0)
const FIRST_PEER: int = 2
## Where the players stand, from STAND_AT, m; each is drawn walking. The
## budgeted case has the first alone.
const PLAYERS: Array[Vector3] = [
	Vector3(-12.0, 0.0, -8.0), Vector3(10.0, 0.0, -14.0),
	Vector3(-4.0, 0.0, 14.0), Vector3(16.0, 0.0, 8.0),
]
const WALK: Vector3 = Vector3(4.0, 0.0, 0.0)
## The lone player's sounds: a step every STEP_TICKS heard STEP_RADIUS m off,
## and a shot (a threat) every SHOT_TICKS heard SHOT_RADIUS m off.
const STEP_TICKS: int = 20
const STEP_RADIUS: float = 14.0
const SHOT_TICKS: int = 120
const SHOT_RADIUS: float = 150.0
## Ticks it runs before measuring, and while measuring.
const WARM_TICKS: int = 120
const MEASURE_TICKS: int = 360
## The design's budget, and the ceiling past which the heavier case fails,
## ms per tick.
const BUDGET_MS: float = 1.5
const REGRESSION_MS: float = 3.0
## How many measurements a case may take to come within the budget.
const ATTEMPTS: int = 3
## States in which a monster is after a player.
const ENGAGED: Array[int] = [
	MonsterStateId.Id.HOWL, MonsterStateId.Id.HUNT, MonsterStateId.Id.WINDUP,
	MonsterStateId.Id.STRIKE, MonsterStateId.Id.RECOVER, MonsterStateId.Id.STAGGER,
]


func test_24_monsters_with_a_player_in_view_think_within_the_budget() -> void:
	var made: Array[Monster] = _dens()
	var player: Player = _player(FIRST_PEER, STAND_AT + PLAYERS[0], STAND, WALK)
	assert_true(await _until_baked(), "the ground is baked")
	var step: SoundSet = SoundFixtures.sound(&"cost_probe_step")
	step.hearing_radius = STEP_RADIUS
	var shot: SoundSet = SoundFixtures.sound(&"rifle_fire_cost_probe")
	shot.hearing_radius = SHOT_RADIUS
	var sounds: Callable = func(tick: int) -> void:
		var feet: Vector3 = player.get_world_position() + Vector3.UP * SOUND_HEIGHT
		if tick % STEP_TICKS == 0:
			Sounds.make(step, feet)
		if tick % SHOT_TICKS == 0:
			Sounds.make(shot, feet + Vector3.UP)
	for tick: int in WARM_TICKS:
		sounds.call(tick)
		await get_tree().physics_frame
	var heard_before: int = packs.minds.hearing.rays_cast
	var mean_ms: float = await _lowest(made, sounds, "1 player in view, heard")
	assert_gt(packs.minds.hearing.rays_cast, heard_before, "Hearing was at work")
	var engaged: int = made.filter(func(m: Monster) -> bool: return ENGAGED.has(m.state)).size()
	assert_gt(engaged, 0, "and the player in view was hunted")
	assert_gt(mean_ms, 0.0, "it was measured")
	assert_lte(mean_ms, BUDGET_MS, "within the design's budget")


func test_24_monsters_among_four_players_are_printed_and_held_to_the_ceiling() -> void:
	var made: Array[Monster] = _dens()
	for index: int in PLAYERS.size():
		_player(FIRST_PEER + index, STAND_AT + PLAYERS[index], STAND, WALK)
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(WARM_TICKS)
	var mean_ms: float = await _lowest(made, func(_tick: int) -> void: pass, "4 players")
	assert_gt(mean_ms, 0.0, "it was measured")
	assert_lte(mean_ms, REGRESSION_MS, "no worse than twice the budget")
	if mean_ms > BUDGET_MS:
		pending("4 players: over the design's %.1f ms budget, %.3f ms a tick" % [BUDGET_MS, mean_ms])


## The six dens of four, each monster turned its own way.
func _dens() -> Array[Monster]:
	var made: Array[Monster] = []
	for index: int in MONSTERS:
		var column: int = index % COLUMNS
		var row: int = index / COLUMNS
		var offset: Vector3 = Vector3(
			(column - (COLUMNS - 1) * 0.5) * SPACING.x, 0.0, (row - 1.5) * SPACING.y
		)
		made.append(_brainy(STAND_AT + offset, TAU * index / MONSTERS, index / PER_DEN))
	return made


## Measures (_measure) until a measurement is within the budget, at most
## ATTEMPTS times; returns the lowest mean, ms a tick.
func _lowest(made: Array[Monster], each_tick: Callable, what: String) -> float:
	var lowest: float = INF
	for attempt: int in ATTEMPTS:
		lowest = minf(lowest, await _measure(made, each_tick, "%s, #%d" % [what, attempt + 1]))
		if lowest <= BUDGET_MS:
			break
	return lowest


## Runs MEASURE_TICKS ticks, calling `each_tick` with the tick's number
## before it, and prints what the minds cost; returns the mean, ms a tick.
func _measure(made: Array[Monster], each_tick: Callable, what: String) -> float:
	var started: int = MonsterBrain.think_usec
	var sensed: int = MonsterBrain.sense_usec
	var moved: int = MonsterBrain.body_usec
	var paths_before: int = _paths(made)
	var rays_before: int = _rays(made)
	for tick: int in MEASURE_TICKS:
		each_tick.call(tick)
		await get_tree().physics_frame
	var mean_ms: float = _per_tick_ms(MonsterBrain.think_usec - started)
	var states: Dictionary[String, int] = {}
	for monster: Monster in made:
		var state_name: String = MonsterStateId.Id.keys()[monster.state]
		states[state_name] = states.get(state_name, 0) + 1
	gut.p("AI cost, %s: %d monsters, %.3f ms a tick on average over %d ticks " % [
		what, MONSTERS, mean_ms, MEASURE_TICKS
	] + "(sensing %.3f ms); bodies' moves %.3f ms more; states %s" % [
		_per_tick_ms(MonsterBrain.sense_usec - sensed),
		_per_tick_ms(MonsterBrain.body_usec - moved), states
	])
	gut.p("Ways asked for: %.2f a tick; sight rays: %.2f a tick" % [
		float(_paths(made) - paths_before) / MEASURE_TICKS,
		float(_rays(made) - rays_before) / MEASURE_TICKS,
	])
	assert_eq(states.get("DEAD", 0), 0)
	return mean_ms


func _per_tick_ms(usec: int) -> float:
	return usec / 1000.0 / MEASURE_TICKS


func _paths(monsters: Array[Monster]) -> int:
	var count: int = 0
	for monster: Monster in monsters:
		var steering: MonsterSteering = _brain(monster).steering
		count += steering.follower.paths_found if steering != null else 0
	return count


func _rays(monsters: Array[Monster]) -> int:
	var count: int = 0
	for monster: Monster in monsters:
		count += _brain(monster).perception.rays_cast()
	return count
