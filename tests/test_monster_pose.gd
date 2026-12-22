extends GutTest
## The Ashmaw's hitbox pose on its own: no scene, no physics.

const TOLERANCE: float = 0.0001
const ROAM: int = MonsterStateId.Id.ROAM
const INVESTIGATE: int = MonsterStateId.Id.INVESTIGATE
const HOWL: int = MonsterStateId.Id.HOWL
const HUNT: int = MonsterStateId.Id.HUNT
const WINDUP: int = MonsterStateId.Id.WINDUP
const STRIKE: int = MonsterStateId.Id.STRIKE
const RECOVER: int = MonsterStateId.Id.RECOVER
const STAGGER: int = MonsterStateId.Id.STAGGER
const DEAD: int = MonsterStateId.Id.DEAD
const LUNGE: int = MonsterFixtures.LUNGE
const RAKE: int = MonsterFixtures.RAKE
const SNIFF: Vector3 = Vector3(0.0, MonsterStateId.SNIFF_PAUSE, 0.0)

## The hitbox table of the design (§4.2), slot by slot: Throat, Head, Chest,
## Belly, Haunch.
const REST_CENTRES: Array[Vector3] = [
	Vector3(0.0, 0.70, -0.88), Vector3(0.0, 0.95, -1.05), Vector3(0.0, 0.78, -0.40),
	Vector3(0.0, 0.66, 0.15), Vector3(0.0, 0.66, 0.60),
]
const REST_RADII: Array[float] = [0.16, 0.22, 0.40, 0.32, 0.34]
const PIVOT: Vector3 = Vector3(0.0, 0.85, -0.55)
## Fine enough to catch any jump a round could notice, s.
const SAMPLE_SECONDS: float = 1.0 / 240.0
## Hitboxes glide; none moves faster than this through any state, m/s.
const MAX_HITBOX_SPEED: float = 4.0

var _archetype: MonsterArchetype
var _centres: PackedVector3Array
var _radii: PackedFloat32Array


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()
	_centres = PackedVector3Array()
	_radii = PackedFloat32Array()


func _pose(
	state: int, t: float, aux: int = -1, param: Vector3 = Vector3.ZERO, yaw: float = 0.0
) -> void:
	MonsterPose.apply(_archetype, state, t, aux, param, yaw, _centres, _radii)


func _assert_rest(why: String) -> void:
	for slot: int in MonsterPose.COUNT:
		assert_almost_eq(_centres[slot], REST_CENTRES[slot], Vector3.ONE * TOLERANCE, why)
		assert_almost_eq(_radii[slot], REST_RADII[slot], TOLERANCE, why)


## How far each slot sits from rest, slot by slot.
func _moves() -> Array[Vector3]:
	var moves: Array[Vector3] = []
	for slot: int in MonsterPose.COUNT:
		moves.append(_centres[slot] - REST_CENTRES[slot])
	return moves


func test_slots_come_in_the_table_order() -> void:
	assert_eq(MonsterPose.COUNT, 5)
	var names: PackedStringArray = ["Throat", "Head", "Chest", "Belly", "Haunch"]
	assert_eq(MonsterPose.NAMES, names)
	var slots: Array[int] = [
		MonsterPose.THROAT, MonsterPose.HEAD, MonsterPose.CHEST, MonsterPose.BELLY,
		MonsterPose.HAUNCH,
	]
	var expected: Array[int] = [0, 1, 2, 3, 4]
	assert_eq(slots, expected)


func test_rest_centres_and_radii_match_the_table() -> void:
	_pose(HUNT, 0.7)
	assert_eq(_centres.size(), MonsterPose.COUNT)
	assert_eq(_radii.size(), MonsterPose.COUNT)
	_assert_rest("hunting stands at rest")
	assert_eq(_archetype.head_pivot, PIVOT)
	assert_almost_eq(_archetype.pose.throat_inflated_radius, 0.24, TOLERANCE)


func test_states_without_a_pose_stand_at_rest() -> void:
	for state: int in [ROAM, MonsterStateId.Id.SEARCH, HUNT, RECOVER, DEAD]:
		for t: float in [0.0, 0.3, 2.0]:
			_pose(state, t)
			_assert_rest("state %d at %.1f s" % [state, t])


func test_throat_swells_from_rest_to_inflated_over_the_lunge_windup() -> void:
	var expected: Dictionary = {
		0.0: 0.16, 0.15: 0.16, 0.25: 0.18, 0.35: 0.20, 0.55: 0.24, 0.9: 0.24,
	}
	for t: float in expected:
		_pose(WINDUP, t, LUNGE)
		var radius: float = expected[t]
		assert_almost_eq(_radii[MonsterPose.THROAT], radius, TOLERANCE, "at %.2f s" % t)


func test_lunge_windup_crouches_chest_head_throat_and_haunch() -> void:
	_pose(WINDUP, 0.5, LUNGE)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3(0.0, -0.12, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.HEAD], Vector3(0.0, -0.12, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.THROAT], Vector3(0.0, -0.12, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.HAUNCH], Vector3(0.0, -0.05, 0.0), Vector3.ONE * TOLERANCE)
	# The belly rides the spine: 0.45 of the way from the haunches to the chest.
	var belly: float = 0.45 * 0.12 + 0.55 * 0.05
	assert_almost_eq(moves[MonsterPose.BELLY], Vector3(0.0, -belly, 0.0), Vector3.ONE * TOLERANCE)


func test_lunge_crouch_eases_in_over_a_quarter_second() -> void:
	_pose(WINDUP, 0.0, LUNGE)
	_assert_rest("the crouch has not begun")
	_pose(WINDUP, 0.125, LUNGE)
	assert_almost_eq(_moves()[MonsterPose.CHEST].y, -0.06, TOLERANCE, "smoothstep halfway")
	_pose(WINDUP, 0.25, LUNGE)
	assert_almost_eq(_moves()[MonsterPose.CHEST].y, -0.12, TOLERANCE, "settled")


func test_rake_windup_cocks_the_head_and_leaves_the_throat_alone() -> void:
	_pose(WINDUP, 0.5, RAKE)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3(0.0, -0.08, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.HAUNCH], Vector3.ZERO, Vector3.ONE * TOLERANCE)
	assert_almost_eq(_radii[MonsterPose.THROAT], 0.16, TOLERANCE, "no swelling for the rake")
	var turned: Vector3 = PIVOT + (REST_CENTRES[MonsterPose.HEAD] - PIVOT).rotated(
		Vector3.UP, deg_to_rad(20.0)
	)
	assert_almost_eq(_centres[MonsterPose.HEAD], turned, Vector3.ONE * TOLERANCE, "+20°, left")
	assert_lt(_centres[MonsterPose.HEAD].x, -0.1)


func test_the_body_freezes_from_the_commit_on() -> void:
	for attack: int in [LUNGE, RAKE]:
		var windup: MonsterAttack = _archetype.attacks[attack]
		_pose(WINDUP, windup.commit_at, attack)
		var at_commit: PackedVector3Array = _centres.duplicate()
		var radii: PackedFloat32Array = _radii.duplicate()
		_pose(WINDUP, windup.windup_seconds, attack)
		assert_eq(_centres, at_commit, "attack %d: centres hold" % attack)
		assert_eq(_radii, radii, "attack %d: radii hold" % attack)


func test_strike_reaches_forward_at_the_contact() -> void:
	var lunge: MonsterAttack = _archetype.attacks[LUNGE]
	_pose(STRIKE, lunge.contact_at, LUNGE)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.HEAD], Vector3(0.0, 0.0, -0.15), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.THROAT], Vector3(0.0, 0.0, -0.15), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3.ZERO, Vector3.ONE * TOLERANCE, "let go")
	var emptying: float = lerpf(0.24, 0.16, lunge.contact_at / lunge.travel_seconds)
	assert_almost_eq(_radii[MonsterPose.THROAT], emptying, TOLERANCE)


func test_strike_starts_where_the_windup_ends_and_ends_at_rest() -> void:
	for attack: int in [LUNGE, RAKE]:
		var strike: MonsterAttack = _archetype.attacks[attack]
		_pose(WINDUP, strike.windup_seconds, attack)
		var crouched: PackedVector3Array = _centres.duplicate()
		var radii: PackedFloat32Array = _radii.duplicate()
		_pose(STRIKE, 0.0, attack)
		for slot: int in MonsterPose.COUNT:
			assert_almost_eq(_centres[slot], crouched[slot], Vector3.ONE * TOLERANCE)
			assert_almost_eq(_radii[slot], radii[slot], TOLERANCE)
		_pose(STRIKE, strike.travel_seconds, attack)
		_assert_rest("attack %d: back at rest by the end of the travel" % attack)


func test_howl_sits_back_and_throws_the_head_up() -> void:
	_pose(HOWL, 0.5)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.HAUNCH], Vector3(0.0, -0.10, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3(0.0, 0.05, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.HEAD], Vector3(0.0, 0.25, 0.20), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.THROAT], Vector3(0.0, 0.25, 0.20), Vector3.ONE * TOLERANCE)


func test_howl_pulse_is_a_sine_of_the_time_into_the_howl() -> void:
	var t: float = 0.2
	while t <= 0.9:
		_pose(HOWL, t)
		var expected: float = 0.22 + 0.02 * sin(TAU * 6.0 * t)
		assert_almost_eq(_radii[MonsterPose.THROAT], expected, TOLERANCE, "at %.3f s" % t)
		t += 0.013
	_pose(HOWL, 0.5 + 1.0 / 24.0)
	assert_almost_eq(_radii[MonsterPose.THROAT], 0.24, TOLERANCE, "a crest")
	_pose(HOWL, 0.5 + 3.0 / 24.0)
	assert_almost_eq(_radii[MonsterPose.THROAT], 0.20, TOLERANCE, "a trough")


func test_howl_eases_in_and_out_within_its_length() -> void:
	_pose(HOWL, 0.0)
	_assert_rest("starts at rest")
	_pose(HOWL, _archetype.howl_seconds)
	_assert_rest("ends at rest")


func test_sniff_pause_lowers_head_and_throat() -> void:
	_pose(ROAM, 1.0, -1, SNIFF)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.HEAD], Vector3(0.0, -0.08, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.THROAT], Vector3(0.0, -0.08, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3.ZERO, Vector3.ONE * TOLERANCE)
	_pose(ROAM, 1.0, -1, Vector3(0.0, 0.0, 0.0))
	_assert_rest("walking, head level")


func test_notice_lifts_the_head_then_lets_it_down() -> void:
	_pose(INVESTIGATE, 0.3)
	assert_almost_eq(_moves()[MonsterPose.HEAD], Vector3(0.0, 0.08, 0.0), Vector3.ONE * TOLERANCE)
	_pose(INVESTIGATE, _archetype.notice_seconds)
	_assert_rest("the notice is over")
	_pose(INVESTIGATE, 3.0)
	_assert_rest("on its way")


func test_light_stagger_knocks_head_and_throat_along_the_hit_and_back() -> void:
	var hit: Vector3 = Vector3(2.0, 0.0, 0.0)
	_pose(STAGGER, 0.15, MonsterStateId.STAGGER_LIGHT, hit)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.HEAD], Vector3(0.10, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.THROAT], Vector3(0.10, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3.ZERO, Vector3.ONE * TOLERANCE)
	_pose(STAGGER, _archetype.light_stagger_seconds, MonsterStateId.STAGGER_LIGHT, hit)
	_assert_rest("back by the end of the stagger")
	_pose(STAGGER, 0.15, MonsterStateId.STAGGER_LIGHT, Vector3.ZERO)
	_assert_rest("no direction, no knock")


func test_heavy_stagger_drives_chest_and_head_down() -> void:
	_pose(STAGGER, 0.45, MonsterStateId.STAGGER_HEAVY, Vector3.RIGHT)
	var moves: Array[Vector3] = _moves()
	assert_almost_eq(moves[MonsterPose.CHEST], Vector3(0.0, -0.25, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.HEAD], Vector3(0.0, -0.20, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(moves[MonsterPose.THROAT], Vector3(0.0, -0.20, 0.0), Vector3.ONE * TOLERANCE)
	_pose(STAGGER, _archetype.heavy_stagger_seconds, MonsterStateId.STAGGER_HEAVY, Vector3.RIGHT)
	_assert_rest("back up by the end")


func test_head_yaw_turns_head_and_throat_about_the_pivot() -> void:
	var yaw: float = deg_to_rad(30.0)
	_pose(HUNT, 0.0, -1, Vector3.ZERO, yaw)
	for slot: int in [MonsterPose.THROAT, MonsterPose.HEAD]:
		var turned: Vector3 = PIVOT + (REST_CENTRES[slot] - PIVOT).rotated(Vector3.UP, yaw)
		assert_almost_eq(_centres[slot], turned, Vector3.ONE * TOLERANCE)
		assert_almost_eq(
			_centres[slot].distance_to(PIVOT), REST_CENTRES[slot].distance_to(PIVOT), TOLERANCE
		)
	assert_lt(_centres[MonsterPose.HEAD].x, 0.0, "positive yaw turns left")
	for slot: int in [MonsterPose.CHEST, MonsterPose.BELLY, MonsterPose.HAUNCH]:
		assert_almost_eq(_centres[slot], REST_CENTRES[slot], Vector3.ONE * TOLERANCE)


func test_head_yaw_is_clamped_at_max_head_yaw() -> void:
	_pose(HUNT, 0.0, -1, Vector3.ZERO, deg_to_rad(60.0))
	var at_limit: PackedVector3Array = _centres.duplicate()
	_pose(HUNT, 0.0, -1, Vector3.ZERO, deg_to_rad(95.0))
	assert_eq(_centres, at_limit, "95° turns no further than 60°")
	_pose(HUNT, 0.0, -1, Vector3.ZERO, deg_to_rad(-60.0))
	var at_right: PackedVector3Array = _centres.duplicate()
	_pose(HUNT, 0.0, -1, Vector3.ZERO, deg_to_rad(-170.0))
	assert_eq(_centres, at_right, "nor the other way")
	_pose(WINDUP, 0.5, RAKE, Vector3.ZERO, deg_to_rad(50.0))
	assert_eq(_centres[MonsterPose.HEAD], at_limit[MonsterPose.HEAD], "the rake's cock is clamped")


func test_identical_inputs_give_identical_outputs() -> void:
	var cases: Array[Array] = [
		[HOWL, 0.4321, -1, Vector3.ZERO, 0.3], [WINDUP, 0.377, LUNGE, Vector3.ZERO, -0.2],
		[STRIKE, 0.21, LUNGE, Vector3.ZERO, 0.0], [STAGGER, 0.09, 0, Vector3(0.3, 0.1, 0.9), 0.5],
		[WINDUP, 0.61, RAKE, Vector3.ZERO, 1.0], [ROAM, 0.07, -1, SNIFF, -0.4],
	]
	var other: MonsterArchetype = MonsterFixtures.ashmaw()
	for args: Array in cases:
		_pose(args[0], args[1], args[2], args[3], args[4])
		var first: PackedVector3Array = _centres.duplicate()
		var first_radii: PackedFloat32Array = _radii.duplicate()
		var centres: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		MonsterPose.apply(other, args[0], args[1], args[2], args[3], args[4], centres, radii)
		assert_eq(centres, first, "same centres for %s" % [args])
		assert_eq(radii, first_radii, "same radii for %s" % [args])
		assert_eq(
			MonsterPose.body_offsets(other, args[0], args[1], args[2], args[3]),
			MonsterPose.body_offsets(_archetype, args[0], args[1], args[2], args[3]),
		)


func test_no_hitbox_jumps_within_or_between_states() -> void:
	var runs: Array[Array] = [
		[ROAM, 2.0, -1, SNIFF], [INVESTIGATE, 1.0, -1, Vector3.ZERO],
		[HOWL, _archetype.howl_seconds, -1, Vector3.ZERO],
		[WINDUP, 1.0, LUNGE, Vector3.ZERO], [STRIKE, 0.45, LUNGE, Vector3.ZERO],
		[WINDUP, 0.8, RAKE, Vector3.ZERO], [STRIKE, 0.25, RAKE, Vector3.ZERO],
		[STAGGER, _archetype.light_stagger_seconds, 0, Vector3(0.0, 0.0, 1.0)],
		[STAGGER, _archetype.heavy_stagger_seconds, 1, Vector3(0.0, 0.0, 1.0)],
	]
	var step_limit: float = MAX_HITBOX_SPEED * SAMPLE_SECONDS
	for run: Array in runs:
		_pose(run[0], 0.0, run[2], run[3])
		var before: PackedVector3Array = _centres.duplicate()
		var worst: float = 0.0
		var t: float = SAMPLE_SECONDS
		while t <= run[1] + SAMPLE_SECONDS:
			_pose(run[0], t, run[2], run[3])
			for slot: int in MonsterPose.COUNT:
				worst = maxf(worst, _centres[slot].distance_to(before[slot]))
			before = _centres.duplicate()
			t += SAMPLE_SECONDS
		assert_lt(worst, step_limit, "state %d (aux %d) glides" % [run[0], run[2]])
	# The held poses with a set length come back to rest by their end.
	_pose(HOWL, _archetype.howl_seconds)
	_assert_rest("howl over")
	_pose(STRIKE, 0.45, LUNGE)
	_assert_rest("strike over")


func test_unknown_attack_stands_at_rest() -> void:
	_pose(WINDUP, 0.5, 7)
	_assert_rest("no such attack")
	_pose(STRIKE, 0.2, -1)
	_assert_rest("no attack at all")


func test_bad_numbers_never_poison_the_pose() -> void:
	_pose(WINDUP, NAN, LUNGE, Vector3(NAN, NAN, NAN), NAN)
	for slot: int in MonsterPose.COUNT:
		assert_true(_centres[slot].is_finite(), "slot %d" % slot)
		assert_true(is_finite(_radii[slot]), "slot %d radius" % slot)
	_pose(STAGGER, 0.1, 0, Vector3(INF, 0.0, 0.0), INF)
	for slot: int in MonsterPose.COUNT:
		assert_true(_centres[slot].is_finite(), "slot %d, infinite inputs" % slot)


func test_body_offsets_carry_what_apply_places() -> void:
	var offsets: Dictionary = MonsterPose.body_offsets(_archetype, WINDUP, 0.5, LUNGE, Vector3.ZERO)
	assert_almost_eq(offsets[MonsterPose.CHEST_DROP] as float, 0.12, TOLERANCE)
	assert_almost_eq(offsets[MonsterPose.HAUNCH_DROP] as float, 0.05, TOLERANCE)
	assert_almost_eq(offsets[MonsterPose.HEAD_RISE] as float, -0.12, TOLERANCE)
	assert_almost_eq(offsets[MonsterPose.HEAD_FORWARD] as float, 0.0, TOLERANCE)
	assert_almost_eq(offsets[MonsterPose.HEAD_TURN] as float, 0.0, TOLERANCE)
	assert_eq(offsets[MonsterPose.HEAD_PUSH], Vector3.ZERO)
	_pose(WINDUP, 0.5, LUNGE)
	var throat: float = offsets[MonsterPose.THROAT_RADIUS]
	assert_almost_eq(throat, _radii[MonsterPose.THROAT], TOLERANCE)
	var howl: Dictionary = MonsterPose.body_offsets(_archetype, HOWL, 0.5, -1, Vector3.ZERO)
	assert_almost_eq(howl[MonsterPose.HEAD_FORWARD] as float, -0.20, TOLERANCE, "back is negative")
	assert_almost_eq(howl[MonsterPose.CHEST_DROP] as float, -0.05, TOLERANCE, "rise: negative drop")


func test_every_amount_comes_from_the_archetype() -> void:
	_archetype.pose.sniff_head_drop = 0.3
	_archetype.attacks[LUNGE].windup_chest_drop = 0.2
	_archetype.pose.howl_pulse_rate = 2.0
	_archetype.head_pivot = Vector3(0.0, 0.85, -0.9)
	_pose(ROAM, 1.0, -1, SNIFF)
	assert_almost_eq(_moves()[MonsterPose.HEAD].y, -0.3, TOLERANCE)
	_pose(WINDUP, 0.5, LUNGE)
	assert_almost_eq(_moves()[MonsterPose.CHEST].y, -0.2, TOLERANCE)
	_pose(HOWL, 0.5 + 0.125)
	assert_almost_eq(_radii[MonsterPose.THROAT], 0.22 + 0.02 * sin(TAU * 2.0 * 0.625), TOLERANCE)
	_pose(HUNT, 0.0, -1, Vector3.ZERO, PI / 2.0)
	var pivot: Vector3 = _archetype.head_pivot
	assert_almost_eq(
		_centres[MonsterPose.HEAD].distance_to(pivot),
		REST_CENTRES[MonsterPose.HEAD].distance_to(pivot), TOLERANCE, "turns about the new pivot"
	)
