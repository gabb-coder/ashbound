extends GutTest
## The Ashmaw's data as shipped: the numbers the design settles on.

const TOLERANCE: float = 0.0001

## The shipped file itself, as the game loads it: these tests only read it.
var _ashmaw: MonsterArchetype = load(MonsterFixtures.ASHMAW_PATH)


func _assert_values(resource: Resource, expected: Dictionary, what: String) -> void:
	for property: StringName in expected:
		var value: Variant = resource.get(property)
		var wanted: Variant = expected[property]
		if wanted is float:
			assert_almost_eq(value as float, wanted as float, TOLERANCE, "%s.%s" % [what, property])
		else:
			assert_eq(value, wanted, "%s.%s" % [what, property])


func test_the_ashmaw_loads_as_an_archetype() -> void:
	assert_not_null(_ashmaw)
	assert_true(_ashmaw is MonsterArchetype)
	assert_not_null(_ashmaw.pose, "with its hitbox pose")


func test_identity_health_and_poise() -> void:
	_assert_values(_ashmaw, {
		&"id": &"ashmaw", &"display_name": "ASHMAW", &"max_health": 180.0,
		&"poise": 80.0, &"poise_regen_delay": 1.0, &"poise_regen_rate": 40.0,
		&"light_stagger_seconds": 0.4, &"heavy_stagger_seconds": 0.9,
		&"heavy_stagger_slide": 0.4, &"stagger_immunity_seconds": 2.0,
	}, "ashmaw")
	var zones: Dictionary[StringName, float] = {&"throat": 2.0, &"head": 1.0, &"body": 0.6}
	assert_eq(_ashmaw.zone_poise_scale, zones)


func test_speeds_rates_and_steering() -> void:
	_assert_values(_ashmaw, {
		&"roam_speed": 1.4, &"search_speed": 2.0, &"investigate_speed": 3.0,
		&"threat_speed": 4.5, &"stalk_speed": 2.5, &"run_speed": 6.5,
		&"acceleration": 6.0, &"braking": 9.0, &"turn_rate_slow": 180.0,
		&"turn_rate_fast": 110.0, &"fast_turn_speed": 3.0, &"max_side_slip": 35.0,
		&"recover_turn_rate": 60.0, &"gravity": 9.81, &"corner_advance": 0.6,
		&"arrive_distance": 0.8, &"slow_down_distance": 1.0, &"repath_interval": 0.5,
		&"repath_goal_move": 1.5,
	}, "ashmaw")


func test_territory_and_pack() -> void:
	_assert_values(_ashmaw, {
		&"roam_radius": 15.0, &"roam_pause_min": 2.0, &"roam_pause_max": 5.0,
		&"follow_leader_min": 4.0, &"follow_leader_max": 6.0, &"leash_radius": 120.0,
		&"pack_size": 3, &"slot_radius": 6.0, &"min_slot_radius": 3.0,
		&"front_cross_penalty": 4.0, &"reslot_move": 1.5, &"reslot_turn": 30.0,
		&"reslot_interval": 0.5, &"separation_distance": 2.4, &"min_spacing": 1.8,
		&"spacing_lead_seconds": 0.3,
		&"separation_acceleration": 4.0, &"stalk_radius": 12.0,
		&"max_attackers_per_target": 2, &"max_windups": 2, &"windup_gap": 0.6,
		&"attack_cooldown": 3.0, &"token_timeout": 3.0, &"token_max_distance": 8.0,
		&"flank_angle": 60.0, &"howl_seconds": 1.1, &"howl_cooldown": 20.0,
		&"notice_seconds": 0.6,
	}, "ashmaw")
	var slots: PackedFloat32Array = [0.0, 75.0, -75.0, 180.0, 130.0, -130.0]
	assert_eq(_ashmaw.slot_angles, slots)


func test_death_strike_geometry_and_sound_timing() -> void:
	_assert_values(_ashmaw, {
		&"collapse_seconds": 0.8, &"corpse_seconds": 20.0, &"sink_seconds": 3.0,
		&"sink_depth": 0.9, &"victim_capsule_radius": 0.4, &"strike_candidate_radius": 8.0,
		&"head_pivot": Vector3(0.0, 0.85, -0.55), &"max_head_yaw": 60.0,
		&"late_sound_tolerance": 0.25, &"timed_sound_tolerance": 0.05,
		&"strides_per_huff_search": 6,
	}, "ashmaw")


func test_lunge_and_rake() -> void:
	assert_eq(_ashmaw.attacks.size(), 2)
	_assert_values(_ashmaw.attacks[MonsterFixtures.LUNGE], {
		&"id": &"lunge", &"damage": 25.0, &"min_range": 1.8, &"max_range": 3.0,
		&"abort_range": 3.4, &"windup_seconds": 1.0, &"commit_at": 0.55,
		&"lead_seconds": 0.35, &"travel_distance": 1.8, &"travel_seconds": 0.45,
		&"contact_at": 0.25, &"bite_radius": 0.45, &"bite_forward": 0.25,
		&"recover_seconds": 0.9, &"strike_loudness": 1.0, &"inflates_throat": true,
		&"windup_chest_drop": 0.12, &"windup_head_drop": 0.12, &"windup_haunch_drop": 0.05,
		&"windup_head_turn": 0.0, &"inflate_from": 0.15, &"strike_reach": 0.15,
	}, "lunge")
	_assert_values(_ashmaw.attacks[MonsterFixtures.RAKE], {
		&"id": &"rake", &"damage": 12.0, &"min_range": 0.0, &"max_range": 1.6,
		&"abort_range": 2.0, &"windup_seconds": 0.8, &"commit_at": 0.4,
		&"lead_seconds": 0.0, &"travel_distance": 0.5, &"travel_seconds": 0.25,
		&"contact_at": 0.1, &"bite_radius": 0.55, &"bite_forward": 0.6,
		&"recover_seconds": 0.6, &"strike_loudness": 0.6, &"inflates_throat": false,
		&"windup_chest_drop": 0.08, &"windup_head_drop": 0.0, &"windup_haunch_drop": 0.0,
		&"windup_head_turn": 20.0, &"strike_reach": 0.15,
	}, "rake")


func test_attack_timings_hang_together() -> void:
	for attack: MonsterAttack in _ashmaw.attacks:
		var what: String = String(attack.id)
		assert_between(attack.commit_at, 0.0, attack.windup_seconds, what + ": commit in windup")
		assert_between(attack.contact_at, 0.0, attack.travel_seconds, what + ": contact in travel")
		assert_lt(attack.min_range, attack.max_range, what + ": a real range")
		assert_gt(attack.abort_range, attack.max_range, what + ": aborts beyond reach")
		assert_lt(attack.windup_ease_seconds, attack.commit_at, what + ": crouched by the commit")
	var lunge: MonsterAttack = _ashmaw.attacks[MonsterFixtures.LUNGE]
	assert_lt(lunge.inflate_from, lunge.commit_at, "the sac swells before the commit")
	# Tell to contact on the victim's screen: the rest of the windup, then
	# the travel up to the jaws closing (design: 0.70 s and 0.50 s).
	assert_almost_eq(lunge.windup_seconds - lunge.commit_at + lunge.contact_at, 0.70, TOLERANCE)
	var rake: MonsterAttack = _ashmaw.attacks[MonsterFixtures.RAKE]
	assert_almost_eq(rake.windup_seconds - rake.commit_at + rake.contact_at, 0.50, TOLERANCE)


func test_each_attack_has_its_sounds() -> void:
	var tells: Dictionary[StringName, StringName] = {
		&"lunge": &"ashmaw_inhale", &"rake": &"ashmaw_hiss",
	}
	for attack: MonsterAttack in _ashmaw.attacks:
		assert_eq(attack.telegraph_sound.id, tells[attack.id], "%s: its own tell" % attack.id)
		assert_eq(attack.strike_sound.id, &"ashmaw_lunge")
		assert_eq(attack.contact_sound.id, &"ashmaw_snap")
	assert_false(_ashmaw.attacks[MonsterFixtures.LUNGE].rakes)
	assert_true(_ashmaw.attacks[MonsterFixtures.RAKE].rakes)


func test_hitbox_rest_table() -> void:
	_assert_values(_ashmaw.pose, {
		&"throat_centre": Vector3(0.0, 0.70, -0.88), &"head_centre": Vector3(0.0, 0.95, -1.05),
		&"chest_centre": Vector3(0.0, 0.78, -0.40), &"belly_centre": Vector3(0.0, 0.66, 0.15),
		&"haunch_centre": Vector3(0.0, 0.66, 0.60), &"throat_radius": 0.16,
		&"head_radius": 0.22, &"chest_radius": 0.40, &"belly_radius": 0.32,
		&"haunch_radius": 0.34, &"throat_inflated_radius": 0.24,
	}, "pose")


func test_get_attack_answers_null_out_of_range() -> void:
	assert_eq(_ashmaw.get_attack(MonsterFixtures.RAKE), _ashmaw.attacks[MonsterFixtures.RAKE])
	assert_null(_ashmaw.get_attack(-1))
	assert_null(_ashmaw.get_attack(2))


func test_script_defaults_are_the_ashmaw() -> void:
	# The classes say their defaults are the Ashmaw's: hold them to it, so a
	# monster built in code and the shipped file cannot drift apart. The
	# resources it is made of have no default.
	_assert_same_values(MonsterArchetype.new(), _ashmaw, [
		&"pose", &"attacks", &"perception", &"sounds",
	])
	_assert_same_values(MonsterPoseSettings.new(), _ashmaw.pose, [])
	_assert_same_values(PerceptionSettings.new(), _ashmaw.perception, [])
	_assert_same_values(MonsterAttack.new(), _ashmaw.attacks[MonsterFixtures.LUNGE], [
		&"telegraph_sound", &"strike_sound", &"contact_sound",
	])
	_assert_same_values(MonsterSounds.new(), _ashmaw.sounds, [
		&"step", &"step_hard", &"breath", &"skid", &"huff", &"howl", &"hurt", &"death", &"sink",
	])


func _assert_same_values(made: Resource, shipped: Resource, skip: Array[StringName]) -> void:
	for property: Dictionary in made.get_property_list():
		var name: StringName = property["name"]
		var usage: int = property["usage"]
		var stored: bool = (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0
		if not stored or skip.has(name):
			continue
		var value: Variant = made.get(name)
		if value is float:
			assert_almost_eq(value as float, shipped.get(name) as float, TOLERANCE, String(name))
		else:
			assert_eq(value, shipped.get(name), String(name))
