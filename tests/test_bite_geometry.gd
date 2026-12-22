extends GutTest
## Where a bite's sphere meets a victim's upright capsule: the pure
## geometry StrikeJudge rules by.

const RADIUS: float = 0.4
const HEIGHT: float = 1.8
const BITE: float = 0.45
## Far from the origin, as canonical positions are.
const FEET: Vector3 = Vector3(604.0, 2.0, -598.0)
const NEAR: float = 0.0001
## Just inside and just outside a boundary, m.
const EDGE: float = 0.002


func _core(centre: Vector3, height: float = HEIGHT) -> Vector3:
	return BiteGeometry.core_point(FEET + centre, FEET, height, RADIUS) - FEET


func test_the_core_runs_from_a_radius_above_the_feet_to_a_radius_below_the_top() -> void:
	assert_almost_eq(_core(Vector3(1.0, 1.0, 0.5)), Vector3(0.0, 1.0, 0.0), Vector3.ONE * NEAR)
	var top: Vector3 = Vector3(0.0, HEIGHT - RADIUS, 0.0)
	assert_almost_eq(_core(Vector3(0.5, 3.0, 0.0)), top, Vector3.ONE * NEAR)
	var bottom: Vector3 = Vector3(0.0, RADIUS, 0.0)
	assert_almost_eq(_core(Vector3(-0.5, -1.0, 0.0)), bottom, Vector3.ONE * NEAR)


func test_a_capsule_shorter_than_its_width_is_a_sphere_at_half_its_height() -> void:
	var low: float = RADIUS
	for centre: Vector3 in [Vector3(1.0, 2.0, 0.0), Vector3(0.0, -1.0, 1.0)]:
		var core: Vector3 = _core(centre, low)
		assert_almost_eq(core, Vector3(0.0, low * 0.5, 0.0), Vector3.ONE * NEAR)


func test_a_bite_reaches_out_to_its_radius_plus_the_capsules() -> void:
	var reach: float = BITE + RADIUS
	var side: Vector3 = Vector3(0.6, 0.0, 0.8)
	var at_chest: Vector3 = FEET + Vector3(0.0, 1.1, 0.0)
	assert_true(BiteGeometry.reaches(at_chest + side * (reach - EDGE), BITE, FEET, HEIGHT, RADIUS))
	assert_false(BiteGeometry.reaches(at_chest + side * (reach + EDGE), BITE, FEET, HEIGHT, RADIUS))
	var crown: Vector3 = FEET + Vector3(0.0, HEIGHT - RADIUS, 0.0)
	assert_true(BiteGeometry.reaches(crown + Vector3.UP * (reach - EDGE), BITE, FEET, HEIGHT, RADIUS))
	assert_false(BiteGeometry.reaches(crown + Vector3.UP * (reach + EDGE), BITE, FEET, HEIGHT, RADIUS))
	var reach_at: float = BiteGeometry.reach(at_chest + side * 0.7, FEET, HEIGHT, RADIUS)
	assert_almost_eq(reach_at, 0.7, NEAR)


func test_the_nearest_point_is_on_the_surface_or_the_centre_inside() -> void:
	var beside: Vector3 = FEET + Vector3(2.0, 1.0, 0.0)
	var on_side: Vector3 = BiteGeometry.surface_point(beside, FEET, HEIGHT, RADIUS)
	assert_almost_eq(on_side, FEET + Vector3(RADIUS, 1.0, 0.0), Vector3.ONE * NEAR)
	var above: Vector3 = FEET + Vector3(0.0, 3.0, 0.0)
	var on_top: Vector3 = BiteGeometry.surface_point(above, FEET, HEIGHT, RADIUS)
	assert_almost_eq(on_top, FEET + Vector3(0.0, HEIGHT, 0.0), Vector3.ONE * NEAR)
	var inside: Vector3 = FEET + Vector3(0.1, 1.0, -0.1)
	assert_eq(BiteGeometry.surface_point(inside, FEET, HEIGHT, RADIUS), inside)
