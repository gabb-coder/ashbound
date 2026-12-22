extends GutTest
## The sums behind how fast a monster notices a player it sees (Awareness):
## the Ashmaw's settings as the design gives them, each factor, and the
## worked examples, integrated look by look as Perception does.

const EXACT: float = 0.0001
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const CROUCH: PlayerStance.Kind = PlayerStance.Kind.CROUCH
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
## Seconds between looks at 10 Hz, and the most a test takes.
const LOOK_GAP: float = 0.1
const MAX_LOOKS: int = 1000
## The design's table for the Ashmaw: field, value.
const TABLE: Dictionary[String, Variant] = {
	"sight_range": 28.0, "near_sight_range": 5.0, "sight_half_angle": 70.0,
	"near_half_angle": 110.0, "focus_half_angle": 25.0, "periphery_factor": 0.35,
	"sight_rate_hz": 10.0, "sight_gain": 2.5, "awareness_decay": 0.25,
	"suspicious_awareness": 0.35, "spotted_awareness": 1.0, "crouch_factor": 0.6,
	"downed_factor": 0.3, "sprint_factor": 1.3, "still_motion_factor": 0.5,
	"motion_full_speed": 4.0, "chest_height_stand": 1.1, "chest_height_crouch": 0.7,
	"chest_height_downed": 0.3, "hearing_scale": 1.4, "occluded_hearing_factor": 0.45,
	"hearing_rays_per_tick": 24, "coalesce_distance": 3.0, "coalesce_seconds": 0.25,
	"localization_error_fraction": 0.08, "localization_error_min": 2.0,
	"memory_seconds": 12.0, "lost_sight_seconds": 3.0, "search_seconds": 10.0,
	"search_radius": 10.0, "search_points": 3, "hit_bearing_distance": 15.0,
	"hit_awareness": 0.5, "hit_bearing_cone": 20.0, "threat_certainty": 0.8,
	"presence_certainty": 0.4, "call_certainty": 0.6, "hit_certainty": 0.5,
}

var _settings: PerceptionSettings


func before_each() -> void:
	_settings = MonsterFixtures.ashmaw().perception


func test_the_ashmaw_perceives_as_the_design_says() -> void:
	for field: String in TABLE:
		assert_eq(_settings.get(field), TABLE[field], field)
	assert_eq(_settings.threat_prefixes, PackedStringArray(["rifle_fire", "impact_"]))
	assert_eq(_settings.call_ids, PackedStringArray(["ashmaw_howl"]))
	assert_eq(_settings.ignore_prefixes, PackedStringArray(["ashmaw_"]))
	var defaults: PerceptionSettings = PerceptionSettings.new()
	for field: String in TABLE:
		assert_eq(defaults.get(field), TABLE[field], "the script's default %s" % field)


func test_the_rate_falls_off_from_the_near_range_to_nothing_at_full_range() -> void:
	assert_eq(Awareness.distance_factor(0.0, _settings), 1.0)
	assert_eq(Awareness.distance_factor(5.0, _settings), 1.0)
	assert_almost_eq(Awareness.distance_factor(14.0, _settings), 14.0 / 23.0, EXACT)
	assert_almost_eq(Awareness.distance_factor(27.0, _settings), 1.0 / 23.0, EXACT)
	assert_eq(Awareness.distance_factor(28.0, _settings), 0.0)
	assert_eq(Awareness.distance_factor(40.0, _settings), 0.0)


func test_focus_counts_fully_the_periphery_less_and_outside_the_cone_nothing() -> void:
	assert_eq(Awareness.angle_factor(0.0, 14.0, _settings), 1.0)
	assert_eq(Awareness.angle_factor(25.0, 14.0, _settings), 1.0)
	assert_almost_eq(Awareness.angle_factor(26.0, 14.0, _settings), 0.35, EXACT)
	assert_almost_eq(Awareness.angle_factor(70.0, 14.0, _settings), 0.35, EXACT)
	assert_eq(Awareness.angle_factor(71.0, 14.0, _settings), 0.0)
	assert_almost_eq(Awareness.angle_factor(110.0, 4.0, _settings), 0.35, EXACT, "near cone")
	assert_eq(Awareness.angle_factor(111.0, 4.0, _settings), 0.0)
	assert_eq(Awareness.angle_factor(100.0, 6.0, _settings), 0.0, "near cone only near")


func test_what_is_in_view() -> void:
	assert_true(Awareness.in_view(28.0, 70.0, _settings))
	assert_false(Awareness.in_view(28.1, 0.0, _settings), "beyond range")
	assert_false(Awareness.in_view(14.0, 71.0, _settings), "outside the cone")
	assert_true(Awareness.in_view(5.0, 110.0, _settings), "within the near cone")
	assert_false(Awareness.in_view(5.0, 111.0, _settings))
	assert_eq(Awareness.half_angle(5.0, _settings), 110.0)
	assert_eq(Awareness.half_angle(5.01, _settings), 70.0)


func test_how_a_player_holds_itself_scales_the_rate() -> void:
	assert_eq(Awareness.stance_factor(STAND, _settings), 1.0)
	assert_eq(Awareness.stance_factor(PlayerStance.Kind.VAULT, _settings), 1.0)
	assert_almost_eq(Awareness.stance_factor(CROUCH, _settings), 0.6, EXACT)
	assert_almost_eq(Awareness.stance_factor(PlayerStance.Kind.SLIDE, _settings), 0.6, EXACT)
	assert_almost_eq(Awareness.stance_factor(PlayerStance.Kind.DOWNED, _settings), 0.3, EXACT)
	assert_almost_eq(Awareness.stance_factor(PlayerStance.Kind.SPRINT, _settings), 1.3, EXACT)


func test_moving_players_are_noticed_faster_up_to_4_m_s() -> void:
	assert_almost_eq(Awareness.motion_factor(0.0, _settings), 0.5, EXACT)
	assert_almost_eq(Awareness.motion_factor(2.0, _settings), 0.75, EXACT)
	assert_almost_eq(Awareness.motion_factor(4.0, _settings), 1.0, EXACT)
	assert_almost_eq(Awareness.motion_factor(9.0, _settings), 1.0, EXACT)


func test_line_of_sight_aims_at_the_chest_for_the_stance() -> void:
	assert_almost_eq(Awareness.chest_height(STAND, _settings), 1.1, EXACT)
	assert_almost_eq(Awareness.chest_height(PlayerStance.Kind.SPRINT, _settings), 1.1, EXACT)
	assert_almost_eq(Awareness.chest_height(CROUCH, _settings), 0.7, EXACT)
	assert_almost_eq(Awareness.chest_height(PlayerStance.Kind.SLIDE, _settings), 0.7, EXACT)
	assert_almost_eq(Awareness.chest_height(PlayerStance.Kind.DOWNED, _settings), 0.3, EXACT)


func test_the_rate_is_the_product_of_every_factor() -> void:
	var rate: float = Awareness.sight_rate(20.0, 40.0, CROUCH, 2.0, _settings)
	assert_almost_eq(rate, 2.5 * (8.0 / 23.0) * 0.35 * 0.6 * 0.75, EXACT)
	assert_eq(Awareness.sight_rate(29.0, 0.0, STAND, 4.0, _settings), 0.0, "out of range")
	assert_eq(Awareness.sight_rate(10.0, 90.0, STAND, 4.0, _settings), 0.0, "out of view")


func test_a_walker_in_focus_at_14_m_is_spotted_in_0_66_s() -> void:
	var rate: float = Awareness.sight_rate(14.0, 0.0, STAND, 4.0, _settings)
	assert_almost_eq(rate, 1.52, 0.005)
	assert_almost_eq(_settings.spotted_awareness / rate, 0.66, 0.005)
	var memory: PlayerMemory = PlayerMemory.new(2, _settings)
	var looks: int = _looks_until(memory, rate, func() -> bool: return memory.spotted)
	assert_eq(looks, 7, "0.7 s at 10 Hz")


func test_a_still_crouched_player_in_the_periphery_at_14_m_takes_2_2_s_then_6_3_s() -> void:
	var rate: float = Awareness.sight_rate(14.0, 50.0, CROUCH, 0.0, _settings)
	assert_almost_eq(rate, 0.16, 0.001)
	assert_almost_eq(_settings.suspicious_awareness / rate, 2.2, 0.01)
	# The design's 6.2 s comes from the rate rounded to 0.16/s: 6.26 s.
	assert_almost_eq(_settings.spotted_awareness / rate, 6.26, 0.01)
	var memory: PlayerMemory = PlayerMemory.new(2, _settings)
	var suspicious: int = _looks_until(memory, rate, memory.is_suspicious)
	assert_almost_eq(suspicious * LOOK_GAP, 2.2, LOOK_GAP)
	var to_spot: int = _looks_until(memory, rate, func() -> bool: return memory.spotted)
	var spotted: int = suspicious + to_spot
	assert_almost_eq(spotted * LOOK_GAP, 6.26, LOOK_GAP)


## Looks, LOOK_GAP apart, at a player gaining `rate` per second until
## `done`; returns how many it took.
func _looks_until(memory: PlayerMemory, rate: float, done: Callable) -> int:
	var looks: int = 0
	while not done.call() and looks < MAX_LOOKS:
		looks += 1
		memory.see(Vector3.ZERO, Vector3.ZERO, 0.0, ALIVE, rate * LOOK_GAP, looks * LOOK_GAP)
	return looks
