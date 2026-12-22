extends GutTest
## How packmates keep off each other as they go (PackSpacing, pure): none
## walks nearer to another than min_spacing, two that meet pass each other,
## and one with nobody by it goes straight.

const TICK: float = 1.0 / 60.0
const HUNT: int = MonsterStateId.Id.HUNT
const SPEED: float = 2.5
## The push acts for this long, as the brain's settings have it, s.
const PUSH_SECONDS: float = 0.5
## Members move in steps here, so they may cut in this much, m.
const SLACK: float = 0.15

var _archetype: MonsterArchetype
var _pack: PackCoordinator
var _now: float = 0.0
var _at: Dictionary[int, Vector3] = {}


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()
	_pack = PackCoordinator.new(_archetype)
	_at.clear()


func _place(id: int, at: Vector3) -> void:
	_at[id] = at
	_pack.update_member(id, at, 0.0, HUNT, _now)


## Walks every member of `goals` to its goal for `seconds`; returns how near
## any two came, m.
func _walk(goals: Dictionary[int, Vector3], seconds: float) -> float:
	var nearest: float = INF
	for tick: int in roundi(seconds / TICK):
		_now += TICK
		var to: Dictionary[int, Vector3] = {}
		for id: int in goals:
			var left: Vector3 = goals[id] - _at[id]
			var wish: Vector3 = left.limit_length(1.0) * SPEED if left.length() > 0.2 else Vector3.ZERO
			var going: Vector3 = _pack.way_round(id, wish) + _pack.separation(id) * PUSH_SECONDS
			to[id] = _at[id] + going * TICK
		for id: int in to:
			_place(id, to[id])
		for one: int in _at:
			for other: int in _at:
				if one < other:
					nearest = minf(nearest, _at[one].distance_to(_at[other]))
	return nearest


func test_with_nobody_by_it_goes_straight() -> void:
	_place(1, Vector3.ZERO)
	_place(2, Vector3(_archetype.separation_distance, 0.0, 0.0))
	assert_eq(_pack.way_round(1, Vector3(SPEED, 0.0, 0.0)), Vector3(SPEED, 0.0, 0.0))
	_place(2, Vector3(-1.0, 0.0, 0.0))
	assert_eq(_pack.way_round(1, Vector3(SPEED, 0.0, 0.0)), Vector3(SPEED, 0.0, 0.0), "behind")


func test_it_turns_aside_sooner_from_one_it_closes_in_on() -> void:
	var apart: float = _archetype.separation_distance + 0.5
	_place(1, Vector3.ZERO)
	_place(2, Vector3(apart, 0.0, 0.0))
	var wish: Vector3 = Vector3(SPEED, 0.0, 0.0)
	assert_eq(_pack.way_round(1, wish), wish, "far enough while they stand")
	_now += TICK
	_place(1, wish * TICK)
	_place(2, Vector3(apart, 0.0, 0.0) - wish * TICK)
	assert_lt(_pack.way_round(1, wish).x, SPEED, "not while they run at each other")


func test_it_never_walks_into_one_at_the_least_spacing_nor_any_faster() -> void:
	_place(1, Vector3.ZERO)
	_place(2, Vector3(_archetype.min_spacing, 0.0, 0.0))
	for degrees: int in range(0, 360, 15):
		var wish: Vector3 = Vector3(SPEED, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(degrees))
		var way: Vector3 = _pack.way_round(1, wish)
		assert_lt(way.x, 0.001, "%d degrees" % degrees)
		assert_lte(way.length(), SPEED + 0.001)


func test_two_that_meet_pass_each_other() -> void:
	_place(1, Vector3.ZERO)
	_place(2, Vector3(8.0, 0.0, 0.0))
	var goals: Dictionary[int, Vector3] = {1: Vector3(8.0, 0.0, 0.0), 2: Vector3.ZERO}
	assert_gt(_walk(goals, 8.0), _archetype.min_spacing - SLACK, "never too near")
	for id: int in goals:
		assert_lt(_at[id].distance_to(goals[id]), 0.5, "and get where they were going")


func test_a_pack_crowding_to_one_spot_keeps_its_spacing() -> void:
	for count: int in [3, 4, 6]:
		before_each()
		var goals: Dictionary[int, Vector3] = {}
		for id: int in range(1, count + 1):
			_place(id, Vector3.FORWARD.rotated(Vector3.UP, id * 0.9) * (6.0 + id))
			goals[id] = Vector3.ZERO
		assert_gt(_walk(goals, 10.0), _archetype.min_spacing - SLACK, "%d of them" % count)
