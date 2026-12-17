extends GutTest

const BODY: StringName = &"body"
const HEAD: StringName = &"head"
const FRAME: float = 1.0 / 120.0

var _settings: HitReactionSettings
var _reaction: HitReaction


func before_each() -> void:
	_settings = HitReactionSettings.new()
	_reaction = HitReaction.new(_settings)


## Runs the reaction for `seconds` and returns the furthest it tilted.
func _peak(reaction: HitReaction, seconds: float = 2.0) -> Vector2:
	var peak: Vector2 = Vector2.ZERO
	for _step: int in int(seconds / FRAME):
		var tilt: Vector2 = reaction.step(FRAME)
		if tilt.length() > peak.length():
			peak = tilt
	return peak


func test_stands_still_until_hit() -> void:
	assert_eq(_reaction.step(FRAME), Vector2.ZERO)
	assert_true(_reaction.is_settled())


func test_a_hit_from_the_front_tips_it_backwards() -> void:
	_reaction.hit(20.0, BODY, Vector3.FORWARD)
	var peak: Vector2 = _peak(_reaction)
	assert_lt(peak.x, -1.0, "turning about +X by a negative angle tips the top towards -Z")
	assert_almost_eq(peak.y, 0.0, 0.001)


func test_a_hit_from_the_side_tips_it_sideways() -> void:
	_reaction.hit(20.0, BODY, Vector3.RIGHT)
	var peak: Vector2 = _peak(_reaction)
	assert_almost_eq(peak.x, 0.0, 0.001)
	assert_lt(peak.y, -1.0, "turning about +Z by a negative angle tips the top towards +X")


func test_harder_hits_tip_it_further() -> void:
	var light: HitReaction = HitReaction.new(_settings)
	light.hit(10.0, BODY, Vector3.FORWARD)
	_reaction.hit(30.0, BODY, Vector3.FORWARD)
	var light_peak: float = _peak(light).length()
	assert_almost_eq(_peak(_reaction).length(), light_peak * 3.0, light_peak * 0.05)


func test_a_head_hit_tips_it_further_than_a_body_hit() -> void:
	assert_almost_eq(
		_reaction.push_for(20.0, HEAD), _reaction.push_for(20.0, BODY) * 1.5, 0.001
	)


func test_the_knock_is_capped() -> void:
	assert_almost_eq(_reaction.push_for(10000.0, HEAD), _settings.max_push, 0.001)


func test_takes_a_jolt_at_once_and_holds_it_before_swinging() -> void:
	_reaction.hit(20.0, BODY, Vector3.FORWARD)
	var jolt: float = _reaction.push_for(20.0, BODY) * _settings.jolt_seconds
	var held: Vector2 = _reaction.step(_settings.hold_seconds * 0.5)
	assert_almost_eq(held.x, -jolt, 0.0001, "still at the jolt during the hold")
	var swinging: Vector2 = _reaction.step(_settings.hold_seconds)
	assert_lt(swinging.x, -jolt, "then it swings on")


func test_settles_back_upright() -> void:
	_reaction.hit(20.0, BODY, Vector3.FORWARD)
	_peak(_reaction, 3.0)
	assert_true(_reaction.is_settled())
	assert_eq(_reaction.step(FRAME), Vector2.ZERO)


func test_a_light_hit_is_a_flinch_not_a_stagger() -> void:
	_reaction.hit(_settings.stagger_damage - 1.0, BODY, Vector3.FORWARD)
	assert_false(_reaction.is_staggered())


func test_a_heavy_hit_staggers_bigger_and_for_longer() -> void:
	var flinch: HitReaction = HitReaction.new(_settings)
	flinch.hit(_settings.stagger_damage - 0.01, BODY, Vector3.FORWARD)
	_reaction.hit(_settings.stagger_damage, BODY, Vector3.FORWARD)
	assert_true(_reaction.is_staggered())
	assert_gt(_peak(_reaction, 1.0).length(), _peak(flinch, 1.0).length() * 1.3)
	assert_true(flinch.is_settled(), "the flinch is over")
	assert_false(_reaction.is_settled(), "the stagger is still going")
	_peak(_reaction, 3.0)
	assert_false(_reaction.is_staggered(), "until it has settled")


func test_same_motion_at_any_frame_rate() -> void:
	var coarse: HitReaction = HitReaction.new(_settings)
	coarse.hit(20.0, BODY, Vector3.FORWARD)
	_reaction.hit(20.0, BODY, Vector3.FORWARD)
	var fine_tilt: Vector2 = Vector2.ZERO
	for _step: int in 60:
		fine_tilt = _reaction.step(0.2 / 60.0)
	var coarse_tilt: Vector2 = Vector2.ZERO
	for _step: int in 6:
		coarse_tilt = coarse.step(0.2 / 6.0)
	assert_almost_eq(fine_tilt.x, coarse_tilt.x, 0.001)


func test_ignores_a_hit_with_no_sideways_direction() -> void:
	_reaction.hit(20.0, BODY, Vector3.DOWN)
	assert_true(_reaction.is_settled())
