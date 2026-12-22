extends GutTest
## Where a pack's members stand round their quarry: the slots laid out from
## where the quarry faces, who gets which, when they are handed out again,
## the cost of a way across the quarry's front, and how members push apart.
## The pure coordinator and PackSlots: no scene, times passed in.

const PEER: int = 7
const START: float = 100.0
## The quarry, canonical.
const QUARRY: Vector3 = Vector3(10.0, 0.0, -20.0)
const HUNT: int = MonsterStateId.Id.HUNT
const NEAR: float = 0.0001
const SEED: int = 5309

var _archetype: MonsterArchetype
var _pack: PackCoordinator
var _now: float = START
var _at: Dictionary[int, Vector3] = {}


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()
	_pack = PackCoordinator.new(_archetype)
	_now = START
	_at.clear()


## Member `id` hunting the quarry from `offset` off where it first stands.
func _place(id: int, offset: Vector3) -> void:
	_at[id] = QUARRY + offset
	_pack.update_member(id, _at[id], 0.0, HUNT, _now)
	_pack.join_engagement(id, PEER)


## `distance` m from the quarry at `degrees` from −Z, positive to the left.
func _bearing(degrees: float, distance: float) -> Vector3:
	return MonsterMotor.forward_of(deg_to_rad(degrees)) * distance


## The quarry seen now at `at`, facing `degrees`.
func _view(degrees: float = 0.0, at: Vector3 = QUARRY) -> Dictionary:
	return {
		PackCoordinator.POSITION: at, PackCoordinator.YAW: deg_to_rad(degrees),
		PackCoordinator.VELOCITY: Vector3.ZERO, PackCoordinator.TIME: _now,
	}


func _slot(id: int, view: Dictionary = {}) -> int:
	return _pack.slot_index_for(id, PEER, view if not view.is_empty() else _view(), _now)


func _slots(ids: Array) -> Array[int]:
	var given: Array[int] = []
	for id: int in ids:
		given.append(_slot(id))
	return given


func test_slot_points_sit_at_their_angles_from_where_the_quarry_faces() -> void:
	var radius: float = _archetype.slot_radius
	var side: float = radius * sin(deg_to_rad(75.0))
	var ahead: float = radius * cos(deg_to_rad(75.0))
	var facing_north: Array[Vector3] = [
		Vector3(0.0, 0.0, -radius), Vector3(-side, 0.0, -ahead), Vector3(side, 0.0, -ahead),
		Vector3(0.0, 0.0, radius),
	]
	var facing_west: Array[Vector3] = [
		Vector3(-radius, 0.0, 0.0), Vector3(-ahead, 0.0, side), Vector3(-ahead, 0.0, -side),
		Vector3(radius, 0.0, 0.0),
	]
	for index: int in facing_north.size():
		var north: Vector3 = PackSlots.slot_point(_archetype, QUARRY, 0.0, index)
		var west: Vector3 = PackSlots.slot_point(_archetype, QUARRY, PI * 0.5, index)
		assert_almost_eq(north, QUARRY + facing_north[index], Vector3.ONE * NEAR)
		assert_almost_eq(west, QUARRY + facing_west[index], Vector3.ONE * NEAR)
	var back_left: Vector3 = PackSlots.slot_point(_archetype, QUARRY, 0.0, 4)
	assert_almost_eq(back_left, QUARRY + _bearing(130.0, radius), Vector3.ONE * NEAR)


func test_a_member_takes_the_slot_nearest_it_from_where_the_quarry_faces() -> void:
	var expected: Dictionary[float, int] = {0.0: 2, -90.0: 0, 90.0: 3, 180.0: 1}
	for degrees: float in expected:
		_pack = PackCoordinator.new(_archetype)
		_place(1, Vector3(6.0, 0.0, 0.0))
		assert_eq(_slot(1, _view(degrees)), expected[degrees], "quarry facing %s°" % degrees)


func test_an_unseen_quarry_is_taken_to_face_the_way_it_last_moved() -> void:
	_place(1, Vector3(0.0, 0.0, -6.0))
	var view: Dictionary = _view()
	view[PackCoordinator.YAW] = NAN
	view[PackCoordinator.VELOCITY] = Vector3(3.0, 0.0, 0.0)
	var index: int = _slot(1, view)
	var expected: Vector3 = PackSlots.slot_point(_archetype, QUARRY, -PI * 0.5, index)
	assert_almost_eq(_pack.slot_point_for(1, PEER, view), expected, Vector3.ONE * NEAR)
	assert_eq(index, 1, "moving east, it has the member on its left")


func test_slots_are_handed_out_again_only_once_the_quarry_turns_enough() -> void:
	_place(1, _bearing(-30.0, _archetype.slot_radius))
	assert_eq(_slot(1, _view(0.0)), 0)
	_now += 1.0
	assert_eq(_slot(1, _view(20.0)), 0, "a 20° turn is under reslot_turn")
	_now += 1.0
	assert_eq(_slot(1, _view(35.0)), 2, "past reslot_turn the nearer slot is taken")


func test_slots_are_handed_out_again_only_once_the_quarry_moves_enough() -> void:
	_place(1, _bearing(-30.0, _archetype.slot_radius))
	assert_eq(_slot(1), 0)
	_now += 1.0
	assert_eq(_slot(1, _view(0.0, QUARRY + Vector3(-1.4, 0.0, 0.0))), 0, "under reslot_move")
	_now += 1.0
	assert_eq(_slot(1, _view(0.0, QUARRY + Vector3(-1.6, 0.0, 0.0))), 2, "past reslot_move")


func test_slots_are_handed_out_again_at_most_every_interval() -> void:
	_place(1, _bearing(-30.0, _archetype.slot_radius))
	assert_eq(_slot(1, _view(0.0)), 0)
	_now += _archetype.reslot_interval * 0.6
	assert_eq(_slot(1, _view(35.0)), 0, "too soon after the last")
	_now = START + _archetype.reslot_interval
	assert_eq(_slot(1, _view(35.0)), 2)


func test_the_member_nearest_the_quarry_chooses_first() -> void:
	# Both are nearest the front slot; the one that joined first is further.
	_place(1, Vector3(0.5, 0.0, -9.0))
	_place(2, Vector3(0.5, 0.0, -4.0))
	assert_eq(_slots([1, 2]), [2, 0] as Array[int])


func test_no_two_members_ever_share_a_slot() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var ids: Array[int] = []
	for id: int in range(1, 8):
		ids.append(id)
		_place(id, _bearing(rng.randf_range(-180.0, 180.0), rng.randf_range(2.0, 10.0)))
		for _round: int in 12:
			_now += _archetype.reslot_interval
			var view: Dictionary = _view(rng.randf_range(-180.0, 180.0))
			var given: Array[int] = []
			for member: int in ids:
				given.append(_slot(member, view))
			var held: Array[int] = given.filter(func(index: int) -> bool: return index >= 0)
			var unique: Dictionary[int, bool] = {}
			for index: int in held:
				unique[index] = true
			assert_eq(unique.size(), held.size(), "%d hunting: %s" % [ids.size(), given])
			var base: int = PackCoordinatorSettings.new().base_slot_count
			var slots: int = base if ids.size() <= base else _archetype.slot_angles.size()
			assert_eq(held.size(), mini(ids.size(), slots), "a slot each while there are slots")
			assert_true(held.all(func(index: int) -> bool: return index < slots))


func test_the_rear_quarter_slots_are_used_only_by_a_hunt_of_more_than_four() -> void:
	var behind: Array[float] = [180.0, 170.0, 190.0, 175.0]
	for id: int in behind.size():
		_place(id + 1, _bearing(behind[id], 6.0 + id))
	assert_eq(_slots([1, 2, 3, 4]), [3, 1, 2, 0] as Array[int])
	_place(5, _bearing(185.0, 6.5))
	var given: Array[int] = _slots([1, 2, 3, 4, 5])
	assert_true(given.has(4) and given.has(5), "both ±130° slots, from five: %s" % [given])


func test_a_way_across_the_quarrys_front_costs_the_penalty() -> void:
	var radius: float = PackCoordinatorSettings.new().front_cross_radius
	var left_front: Vector3 = QUARRY + Vector3(-5.8, 0.0, -1.5)
	var right_front: Vector3 = QUARRY + Vector3(1.0, 0.0, -1.0)
	assert_true(PackSlots.crosses_front(right_front, left_front, QUARRY, 0.0, radius))
	var far_right: Vector3 = QUARRY + Vector3(2.0, 0.0, -radius - 1.0)
	var far_left: Vector3 = QUARRY + Vector3(-2.0, 0.0, -radius - 1.0)
	assert_false(PackSlots.crosses_front(far_right, far_left, QUARRY, 0.0, radius), "too far ahead")
	var back_right: Vector3 = QUARRY + Vector3(2.0, 0.0, 1.0)
	var back_left: Vector3 = QUARRY + Vector3(-2.0, 0.0, 1.0)
	assert_false(PackSlots.crosses_front(back_right, back_left, QUARRY, 0.0, radius), "behind it")
	assert_true(PackSlots.crosses_front(back_right, back_left, QUARRY, PI, radius), "turned round")
	# Members 1 and 2 are nearer and take slots 0 and 2. The left slot is the
	# nearer of the two left, but the way to it crosses close in front.
	_place(1, Vector3(0.0, 0.0, -1.0))
	_place(2, Vector3(1.2, 0.0, 0.0))
	_place(3, Vector3(1.0, 0.0, -1.0))
	assert_eq(_slots([1, 2, 3]), [0, 2, 3] as Array[int])


func test_separation_pushes_apart_by_closeness() -> void:
	var push_at_most: float = _archetype.separation_acceleration
	_place(1, Vector3.ZERO)
	_place(2, Vector3(_archetype.separation_distance * 0.5, 0.0, 0.0))
	var push: Vector3 = _pack.separation(1)
	assert_almost_eq(push, Vector3.LEFT * push_at_most * 0.5, Vector3.ONE * NEAR)
	assert_almost_eq(_pack.separation(2), -push, Vector3.ONE * NEAR)
	# Just past it: positions are single precision.
	_place(2, Vector3(_archetype.separation_distance + 0.001, 0.0, 0.0))
	assert_eq(_pack.separation(1), Vector3.ZERO, "no push from the separation distance on")
	_place(2, Vector3.ZERO)
	assert_almost_eq(_pack.separation(1).length(), push_at_most, NEAR, "on one spot: full push")
	assert_almost_eq(_pack.separation(1), -_pack.separation(2), Vector3.ONE * NEAR)
	_place(3, Vector3(0.0, 0.0, 0.1))
	assert_almost_eq(_pack.separation(1).length(), push_at_most, NEAR, "never more in all")
