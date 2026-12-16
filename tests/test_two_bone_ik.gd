extends GutTest
## Bending a two-part limb to reach a target.

const UPPER: float = 0.4
const LOWER: float = 0.3
const ROOT: Vector3 = Vector3(1.0, 2.0, -3.0)
const TOLERANCE: float = 0.0001
const TARGETS: Array[Vector3] = [
	Vector3(0.0, -0.5, 0.0), Vector3(0.3, -0.4, -0.2), Vector3(-0.2, 0.1, 0.4),
	Vector3(0.0, -0.69, 0.0), Vector3(0.05, -0.11, 0.0),
]


func test_both_parts_keep_their_length() -> void:
	for offset: Vector3 in TARGETS:
		var target: Vector3 = ROOT + offset
		var joint: Vector3 = TwoBoneIk.solve(ROOT, target, UPPER, LOWER, Vector3.FORWARD)
		var end: Vector3 = TwoBoneIk.reach(ROOT, target, UPPER, LOWER)
		assert_almost_eq(ROOT.distance_to(joint), UPPER, TOLERANCE)
		assert_almost_eq(joint.distance_to(end), LOWER, TOLERANCE)


func test_a_target_within_reach_is_reached() -> void:
	for offset: Vector3 in TARGETS:
		var end: Vector3 = TwoBoneIk.reach(ROOT, ROOT + offset, UPPER, LOWER)
		assert_almost_eq(end, ROOT + offset, Vector3.ONE * TOLERANCE)


func test_a_target_too_far_is_pointed_at_with_a_straight_limb() -> void:
	var end: Vector3 = TwoBoneIk.reach(ROOT, ROOT + Vector3.DOWN * 5.0, UPPER, LOWER)
	assert_almost_eq(end, ROOT + Vector3.DOWN * (UPPER + LOWER), Vector3.ONE * 0.002)
	var joint: Vector3 = TwoBoneIk.solve(
		ROOT, ROOT + Vector3.DOWN * 5.0, UPPER, LOWER, Vector3.FORWARD
	)
	assert_almost_eq(joint.y, ROOT.y - UPPER, 0.002)


func test_a_target_too_close_keeps_the_limb_folded_not_broken() -> void:
	var target: Vector3 = ROOT + Vector3.DOWN * 0.01
	var joint: Vector3 = TwoBoneIk.solve(ROOT, target, UPPER, LOWER, Vector3.FORWARD)
	var end: Vector3 = TwoBoneIk.reach(ROOT, target, UPPER, LOWER)
	assert_almost_eq(ROOT.distance_to(joint), UPPER, TOLERANCE)
	assert_almost_eq(joint.distance_to(end), LOWER, TOLERANCE)


func test_the_joint_bends_towards_the_pole() -> void:
	var target: Vector3 = ROOT + Vector3.DOWN * 0.5
	var forward: Vector3 = TwoBoneIk.solve(ROOT, target, UPPER, LOWER, Vector3.FORWARD)
	var back: Vector3 = TwoBoneIk.solve(ROOT, target, UPPER, LOWER, Vector3.BACK)
	assert_lt(forward.z, ROOT.z - 0.05)
	assert_gt(back.z, ROOT.z + 0.05)
	assert_almost_eq(forward.x, ROOT.x, TOLERANCE)


func test_a_pole_along_the_limb_still_gives_a_bend() -> void:
	var target: Vector3 = ROOT + Vector3.DOWN * 0.5
	var joint: Vector3 = TwoBoneIk.solve(ROOT, target, UPPER, LOWER, Vector3.DOWN)
	assert_true(joint.is_finite())
	assert_almost_eq(ROOT.distance_to(joint), UPPER, TOLERANCE)


func test_a_segment_hangs_from_its_start_towards_its_end() -> void:
	var from: Vector3 = Vector3(0.2, 1.0, 0.0)
	var to: Vector3 = Vector3(0.2, 0.7, -0.4)
	var placed: Transform3D = TwoBoneIk.segment(from, to, Vector3.FORWARD)
	assert_almost_eq(placed.origin, from, Vector3.ONE * TOLERANCE)
	assert_almost_eq(placed * Vector3(0.0, -0.5, 0.0), to, Vector3.ONE * TOLERANCE)
	assert_true(placed.basis.is_equal_approx(placed.basis.orthonormalized()))
	assert_almost_eq(placed.basis.determinant(), 1.0, TOLERANCE)
	assert_lt((placed.basis * Vector3.FORWARD).dot(Vector3.BACK), 0.0, "its front faces forward")


func test_a_segment_pointing_straight_at_its_front_is_still_sound() -> void:
	var placed: Transform3D = TwoBoneIk.segment(Vector3.ZERO, Vector3.FORWARD, Vector3.FORWARD)
	assert_true(placed.basis.is_finite())
	assert_almost_eq(placed.basis.determinant(), 1.0, TOLERANCE)
