extends GutTest

const SETTINGS: FoleySettings = preload("res://src/player/default_foley_settings.tres")

var _feet: FootstepFoley
var _gear: GearFoley
var _state: MovementState


func before_each() -> void:
	_feet = FootstepFoley.new(SETTINGS)
	_gear = GearFoley.new(SETTINGS)
	_state = MovementState.new()
	_feet.update(_state)
	_gear.update(_state)


func _kinds(done: Array[FootstepFoley.Footwork]) -> Array[FootstepFoley.Kind]:
	var kinds: Array[FootstepFoley.Kind] = []
	for work: FootstepFoley.Footwork in done:
		kinds.append(work.kind)
	return kinds


func test_a_body_standing_still_makes_no_sound() -> void:
	for step: int in 10:
		assert_eq(_feet.update(_state).size(), 0)
		assert_eq(_gear.update(_state), 0.0)


func test_each_footfall_is_heard_once_on_the_step_it_lands() -> void:
	var heard: int = 0
	for step: int in 12:
		_state.step_count = step / 4
		var done: Array[FootstepFoley.Footwork] = _feet.update(_state)
		heard += done.size()
		if step in [4, 8]:
			assert_eq(_kinds(done), [FootstepFoley.Kind.FOOTFALL] as Array[FootstepFoley.Kind])
	assert_eq(heard, 2, "two footfalls in twelve steps")


func test_a_body_already_walking_when_first_seen_does_not_make_up_a_footfall() -> void:
	var late: FootstepFoley = FootstepFoley.new(SETTINGS)
	_state.step_count = 40
	assert_eq(late.update(_state).size(), 0)
	_state.step_count = 41
	assert_eq(late.update(_state).size(), 1)


func test_a_footfall_is_louder_at_a_sprint_and_quieter_in_a_crouch() -> void:
	var walk: float = _feet.footfall_loudness(_state)
	assert_almost_eq(walk, SETTINGS.walk_loudness, 0.0001)
	_state.sprint_share = 1.0
	assert_almost_eq(_feet.footfall_loudness(_state), SETTINGS.sprint_loudness, 0.0001)
	_state.sprint_share = 0.0
	_state.crouch_amount = 1.0
	var crouched: float = _feet.footfall_loudness(_state)
	assert_almost_eq(crouched, SETTINGS.walk_loudness * SETTINGS.crouch_scale, 0.0001)
	assert_lt(crouched, walk)


func test_no_footfall_is_heard_in_the_air() -> void:
	_state.on_floor = false
	_state.step_count = 3
	assert_eq(_feet.update(_state).size(), 0)


func test_a_jump_is_heard_as_it_leaves_the_ground_and_a_step_off_an_edge_is_not() -> void:
	_state.on_floor = false
	_state.velocity = Vector3(0.0, 4.0, 0.0)
	var done: Array[FootstepFoley.Footwork] = _feet.update(_state)
	assert_eq(_kinds(done), [FootstepFoley.Kind.JUMP] as Array[FootstepFoley.Kind])
	assert_almost_eq(done[0].loudness, SETTINGS.jump_loudness, 0.0001)
	assert_eq(_feet.update(_state).size(), 0, "once")

	var walker: FootstepFoley = FootstepFoley.new(SETTINGS)
	var edge: MovementState = MovementState.new()
	walker.update(edge)
	edge.on_floor = false
	edge.velocity = Vector3(3.0, -0.2, 0.0)
	assert_eq(walker.update(edge).size(), 0)


func test_a_landing_is_heard_once_and_harder_ones_are_louder() -> void:
	_state.landing_speed = 3.0
	var done: Array[FootstepFoley.Footwork] = _feet.update(_state)
	assert_eq(_kinds(done), [FootstepFoley.Kind.LANDING] as Array[FootstepFoley.Kind])
	_state.landing_speed = 0.0
	assert_eq(_feet.update(_state).size(), 0)
	var soft: float = _feet.landing_loudness(SETTINGS.soft_landing_speed * 0.5)
	var hard: float = _feet.landing_loudness(SETTINGS.hard_landing_speed)
	assert_almost_eq(soft, SETTINGS.soft_landing_loudness, 0.0001)
	assert_almost_eq(hard, 1.0, 0.0001)
	assert_between(_feet.landing_loudness(4.5), soft + 0.01, hard - 0.01)
	assert_almost_eq(_feet.landing_loudness(30.0), 1.0, 0.0001, "never more than full")


func test_settling_onto_the_ground_is_not_a_landing() -> void:
	_feet.update(_state)
	_state.landing_speed = SETTINGS.quiet_landing_speed * 0.5
	assert_eq(_feet.update(_state).size(), 0, "a body put down where it spawns makes no thud")
	_state.landing_speed = SETTINGS.quiet_landing_speed
	assert_eq(_feet.update(_state).size(), 1)


func test_a_landing_that_is_also_a_footfall_is_heard_as_the_landing() -> void:
	_state.landing_speed = 4.0
	_state.step_count = 1
	assert_eq(_kinds(_feet.update(_state)), [FootstepFoley.Kind.LANDING] as Array[FootstepFoley.Kind])


func test_a_slide_is_heard_as_it_starts_and_louder_the_faster() -> void:
	_state.stance = PlayerStance.Kind.SLIDE
	_state.velocity = Vector3(SETTINGS.slide_full_speed * 0.5, 0.0, 0.0)
	var done: Array[FootstepFoley.Footwork] = _feet.update(_state)
	assert_eq(_kinds(done), [FootstepFoley.Kind.SLIDE] as Array[FootstepFoley.Kind])
	assert_almost_eq(done[0].loudness, 0.5, 0.0001)
	assert_eq(_feet.update(_state).size(), 0, "not again while it lasts")


func test_a_long_slide_goes_on_being_heard_by_how_far_it_goes() -> void:
	_state.stance = PlayerStance.Kind.SLIDE
	_state.velocity = Vector3(3.0, -4.0, 0.0)
	var delta: float = 1.0 / 60.0
	var at: PackedFloat32Array = []
	for _step: int in roundi(SETTINGS.slide_scrape_distance * 4.5 / 5.0 / delta):
		_state.advance_slide(delta)
		for work: FootstepFoley.Footwork in _feet.update(_state):
			assert_eq(work.kind, FootstepFoley.Kind.SLIDE)
			assert_almost_eq(work.loudness, 5.0 / SETTINGS.slide_full_speed, 0.0001, "down the face")
			at.append(_state.slid)
	assert_eq(at.size(), 5, "as it starts and four times on the way")
	assert_almost_eq(at[4] - at[3], SETTINGS.slide_scrape_distance, 0.1)
	_state.on_floor = false
	var slid: float = _state.slid
	_state.advance_slide(delta)
	assert_eq(_state.slid, slid, "it does not scrape on air")
	_state.stance = PlayerStance.Kind.STAND
	_state.advance_slide(delta)
	assert_eq(_state.slid, 0.0)


func test_coming_down_off_a_climb_is_a_footfall() -> void:
	_state.stance = PlayerStance.Kind.VAULT
	assert_eq(_feet.update(_state).size(), 0)
	_state.stance = PlayerStance.Kind.STAND
	assert_eq(_kinds(_feet.update(_state)), [FootstepFoley.Kind.FOOTFALL] as Array[FootstepFoley.Kind])


func test_gear_shifts_on_a_change_of_stance_by_how_much_the_body_moves() -> void:
	_state.stance = PlayerStance.Kind.CROUCH
	assert_almost_eq(_gear.update(_state), SETTINGS.crouch_shift, 0.0001)
	assert_eq(_gear.update(_state), 0.0, "once")
	_state.stance = PlayerStance.Kind.STAND
	assert_almost_eq(_gear.update(_state), SETTINGS.crouch_shift, 0.0001)
	_state.stance = PlayerStance.Kind.SPRINT
	assert_almost_eq(_gear.update(_state), SETTINGS.sprint_shift, 0.0001)
	_state.stance = PlayerStance.Kind.VAULT
	assert_almost_eq(_gear.update(_state), SETTINGS.vault_shift, 0.0001)
	_state.stance = PlayerStance.Kind.STAND
	assert_gt(_gear.update(_state), 0.0)
	_state.stance = PlayerStance.Kind.SLIDE
	assert_eq(_gear.update(_state), 0.0, "a slide is the body on the ground, not gear")


func test_gear_shifts_as_the_weapon_starts_up_and_as_it_starts_down() -> void:
	var heard: Array[float] = []
	for amount: float in [0.2, 0.5, 0.8, 1.0, 1.0, 1.0, 0.7, 0.3, 0.0, 0.0]:
		_state.aim_amount = amount
		heard.append(_gear.update(_state))
	var shift: float = SETTINGS.aim_shift
	assert_eq(heard, [shift, 0.0, 0.0, 0.0, 0.0, 0.0, shift, 0.0, 0.0, 0.0] as Array[float])


func test_a_body_already_crouched_and_aiming_when_first_seen_makes_no_sound() -> void:
	var late: GearFoley = GearFoley.new(SETTINGS)
	_state.stance = PlayerStance.Kind.CROUCH
	_state.aim_amount = 1.0
	assert_eq(late.update(_state), 0.0)
	assert_eq(late.update(_state), 0.0)


func test_the_settings_have_every_sound_a_body_makes() -> void:
	assert_not_null(SETTINGS.land)
	assert_not_null(SETTINGS.slide)
	assert_not_null(SETTINGS.gear_shift)
	assert_lt(SETTINGS.walk_loudness, SETTINGS.sprint_loudness)
	assert_lt(SETTINGS.quiet_landing_speed, SETTINGS.soft_landing_speed)
	assert_lt(SETTINGS.soft_landing_speed, SETTINGS.hard_landing_speed)
