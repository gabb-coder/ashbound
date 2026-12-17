extends GutTest

const TOLERANCE: float = 0.0001

var _settings: SpreadSettings
var _spread: SpreadModel
var _state: MovementState


func before_each() -> void:
	_settings = SpreadSettings.new()
	_settings.hip_degrees = 2.0
	_settings.aimed_degrees = 0.1
	_settings.crouch_scale = 0.5
	_settings.move_degrees_per_speed = 0.5
	_settings.move_speed_limit = 6.0
	_settings.aimed_move_share = 0.25
	_settings.airborne_degrees = 3.0
	_settings.per_shot_degrees = 0.4
	_settings.sustained_limit_degrees = 1.0
	_settings.recovery_degrees_per_second = 2.0
	_settings.aimed_sustained_share = 0.5
	_spread = SpreadModel.new(_settings)
	_state = MovementState.new()


func test_standing_still_at_the_hip_gives_the_hip_spread() -> void:
	assert_almost_eq(_spread.get_degrees(_state), 2.0, TOLERANCE)


func test_aiming_tightens_the_spread_as_the_sights_come_up() -> void:
	_state.aim_amount = 0.5
	assert_almost_eq(_spread.get_degrees(_state), 1.05, TOLERANCE)
	_state.aim_amount = 1.0
	assert_almost_eq(_spread.get_degrees(_state), 0.1, TOLERANCE)


func test_crouching_steadies_the_weapon() -> void:
	_state.crouch_amount = 1.0
	assert_almost_eq(_spread.get_degrees(_state), 1.0, TOLERANCE)


func test_moving_opens_the_spread_up_to_a_limit() -> void:
	_state.velocity = Vector3(3.0, 0.0, 4.0)
	assert_almost_eq(_spread.get_degrees(_state), 2.0 + 5.0 * 0.5, TOLERANCE)
	_state.velocity = Vector3(0.0, 0.0, 40.0)
	assert_almost_eq(_spread.get_degrees(_state), 2.0 + 6.0 * 0.5, TOLERANCE)


func test_falling_speed_is_not_ground_speed() -> void:
	_state.velocity = Vector3(0.0, -9.0, 0.0)
	assert_almost_eq(_spread.get_degrees(_state), 2.0, TOLERANCE)


func test_moving_costs_less_with_the_sights_up() -> void:
	_state.velocity = Vector3(0.0, 0.0, 4.0)
	_state.aim_amount = 1.0
	assert_almost_eq(_spread.get_degrees(_state), 0.1 + 4.0 * 0.5 * 0.25, TOLERANCE)


func test_being_off_the_ground_adds_its_penalty_whatever_the_stance() -> void:
	_state.on_floor = false
	_state.crouch_amount = 1.0
	assert_almost_eq(_spread.get_degrees(_state), 2.0 * 0.5 + 3.0, TOLERANCE)


func test_sustained_fire_builds_up_to_its_limit() -> void:
	_spread.add_shot()
	assert_almost_eq(_spread.get_degrees(_state), 2.4, TOLERANCE)
	for _shot: int in 10:
		_spread.add_shot()
	assert_almost_eq(_spread.get_sustained_degrees(), 1.0, TOLERANCE)
	assert_almost_eq(_spread.get_degrees(_state), 3.0, TOLERANCE)


func test_the_weapon_steadies_again_at_its_recovery_rate() -> void:
	for _shot: int in 10:
		_spread.add_shot()
	_spread.update(0.25)
	assert_almost_eq(_spread.get_sustained_degrees(), 0.5, TOLERANCE)
	_spread.update(1.0)
	assert_eq(_spread.get_sustained_degrees(), 0.0)
	assert_almost_eq(_spread.get_degrees(_state), 2.0, TOLERANCE)


func test_sustained_fire_costs_less_with_the_sights_up() -> void:
	_spread.add_shot()
	_state.aim_amount = 1.0
	assert_almost_eq(_spread.get_degrees(_state), 0.1 + 0.4 * 0.5, TOLERANCE)


func test_the_rifle_is_far_more_accurate_aimed_than_from_the_hip() -> void:
	var rifle: WeaponData = load("res://src/weapons/rifle.tres")
	var spread: SpreadModel = SpreadModel.new(rifle.spread)
	var hip: float = spread.get_degrees(_state)
	_state.aim_amount = 1.0
	assert_lt(spread.get_degrees(_state), hip * 0.2)
