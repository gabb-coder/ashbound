extends VitalsLinkCase
## Which downed teammate the local player's revive search offers and asks
## the host for: never one someone else is already reviving, so a player
## holding interact takes over once that revive ends; the nearer of two; and
## the same one across a floating-origin shift, so a revive under way goes
## on.

## Another teammate: a second reviver, or a second downed player.
const OTHER: int = 3
## Two downed teammates, both inside the trigger, one nearer, m.
const NEARER: Vector3 = Vector3(0.8, 0.0, 0.0)
const FURTHER: Vector3 = Vector3(-1.6, 0.0, 0.0)
## Where the local player stands for the origin to shift under it, and the
## threshold that makes it, m.
const NEAR_SHIFT: Vector3 = Vector3(1.2, 0.0, 0.0)
const LOW_SHIFT_THRESHOLD: float = 1.0
const SHIFT_TICKS: int = 6

var _saved_threshold: float


func before_each() -> void:
	super()
	_saved_threshold = WorldOrigin.shift_threshold


func after_each() -> void:
	WorldOrigin.shift_threshold = _saved_threshold
	super()


func test_a_player_holding_on_takes_over_once_the_first_reviver_lets_go() -> void:
	var me: Player = await spawn_local()
	downed_teammate_near(me, IN_REACH)
	add_teammate(OTHER, me.get_world_position() + IN_REACH)
	health._take_revive_request(OTHER, TEAMMATE, true)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, OTHER, "someone else got there first")
	Input.action_press(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(me.get_vitals_link().get_reach_target(), 0, "no prompt to revive them meanwhile")
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, OTHER)
	health._take_revive_request(OTHER, TEAMMATE, false)
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, LOCAL, "taken over, still holding")
	assert_eq(announced, [TEAMMATE], "offered once it was free")


func test_of_two_down_in_reach_the_nearer_is_revived_when_it_was_down_first() -> void:
	await _nearer_of_two(true)


func test_of_two_down_in_reach_the_nearer_is_revived_when_it_went_down_second() -> void:
	await _nearer_of_two(false)


func test_an_origin_shift_in_the_middle_of_a_revive_lets_it_go_on() -> void:
	floor_body.add_child(OriginShiftFollower.new())
	var me: Player = await spawn_local(NEAR_SHIFT)
	downed_teammate_near(me, IN_REACH)
	Input.action_press(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, LOCAL, "a revive under way")
	var started: float = health.get_vitals(TEAMMATE).revive_started_at
	raised.clear()
	WorldOrigin.shift_threshold = LOW_SHIFT_THRESHOLD
	var reach: Array[int] = []
	for _tick: int in SHIFT_TICKS:
		await ticks(1)
		reach.append(me.get_vitals_link().get_reach_target())
	assert_ne(WorldOrigin.offset, Vector3i.ZERO, "the origin moved")
	assert_false(reach.has(0), "the teammate stayed in reach on every tick: %s" % [reach])
	assert_eq(revive_entries(), [], "the revive was neither called off nor started again")
	assert_eq(health.get_vitals(TEAMMATE).revive_started_at, started)


## Two downed teammates in reach, the nearer one TEAMMATE; `nearer_first`
## puts it down (and its trigger in the world) before the other.
func _nearer_of_two(nearer_first: bool) -> void:
	var me: Player = await spawn_local()
	var order: Array[Array] = [[NEARER, TEAMMATE], [FURTHER, OTHER]]
	if not nearer_first:
		order.reverse()
	for placed: Array in order:
		downed_teammate_near(me, placed[0], placed[1])
	await ticks(SEARCH_TICKS)
	assert_eq(me.get_vitals_link().get_reach_target(), TEAMMATE, "the nearer is offered")
	Input.action_press(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, LOCAL, "and revived")
	assert_eq(health.get_vitals(OTHER).reviver_peer_id, 0)
