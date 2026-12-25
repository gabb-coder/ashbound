extends StoryLevelCase
## The vents and their lids: what is held E on there, and that the light, the
## glowing ground, the lid, the clay and the sounds all say what the story
## does, for whoever sees it happen and for whoever comes later.

const TWO: StringName = &"vent.two"
const FIVE: StringName = &"vent.five"
const SIX: StringName = &"vent.six"
## Their glowing patches, by place in the ground's list.
const PATCH_TWO: int = 1
const PATCH_FIVE: int = 4
const PATCH_OTHER: int = 0
## How bright every patch glows in free roam (sandbox.tscn).
const GLOW: float = 1.9


func test_a_vent_nobody_has_touched_burns_as_in_free_roam() -> void:
	await wait_process_frames(3)
	for patch: int in 7:
		assert_almost_eq(_ground_heat(patch), GLOW, 0.001)
	assert_almost_eq(_light("Vent2").light_energy, 0.8, 0.001)
	assert_true((_vent(TWO).get_node("Fire") as LoopingSound).playing)


func test_carrying_setting_and_packing_a_lid() -> void:
	Story.change({&"step": &"lid_two"})
	assert_true(_may(&"take.lid.a"))
	assert_false(_may(&"set.vent.two"), "nothing in hand to set")
	assert_false(_may(&"pack.vent.two"), "nothing there to pack")
	_complete(&"take.lid.a")
	assert_eq(Story.carried_by(ME), &"lid.a")
	assert_false(_lid(0).visible, "it is in someone's hands")
	assert_false(_may(&"take.lid.b"), "one at a time")
	assert_true(_may(&"set.vent.two"))
	_complete(&"set.vent.two")
	assert_eq(Story.state.flag(TWO), StoryState.LID_SET)
	assert_eq(Story.state.flag(&"vent.two.lid"), &"lid.a")
	assert_eq(Story.carried_by(ME), &"")
	assert_true(_lid(0).visible)
	assert_almost_eq(_lid(0).global_position, _vent(TWO).global_position, Vector3.ONE * 0.01)
	assert_true(_may(&"pack.vent.two"))
	_complete(&"pack.vent.two", [ME, 7])
	assert_eq(Story.state.flag(TWO), StoryState.LID_LIDDED)
	assert_eq(Story.state.get_value(&"vent.two.packed"), 1.0)
	assert_false(_may(&"pack.vent.two"))
	assert_false(_may(&"take.lid.a"), "a sealed lid stays")


func test_a_lid_goes_only_on_the_vent_whose_turn_it_is() -> void:
	Story.change({&"step": &"lid_two"})
	_complete(&"take.lid.a")
	assert_true(_may(&"set.vent.two"))
	assert_false(_may(&"set.vent.five"))
	assert_false(_may(&"set.vent.six"))
	Story.change({&"step": &"lid_five"})
	assert_false(_may(&"set.vent.two"))
	assert_true(_may(&"set.vent.five"))


func test_the_vent_whose_turn_it_is_smokes_highest_until_it_has_its_lid() -> void:
	Story.change({&"step": &"lid_two"})
	await wait_seconds(1.6)
	assert_almost_eq(_smoke_size(TWO), FEEL.wanted_plume, 0.05)
	assert_almost_eq(_smoke_size(FIVE), 1.0, 0.001)
	_set_lid(TWO, &"lid.a")
	await wait_seconds(1.6)
	assert_almost_eq(_smoke_size(TWO), 1.0, 0.05)


func _smoke_size(id: StringName) -> float:
	return (_vent(id).get_node("Smoke") as Node3D).scale.y


func test_the_holds_take_as_long_as_the_plan_says() -> void:
	assert_eq(_level.get_holdable(&"set.vent.six").seconds, 1.5)
	assert_eq(_level.get_holdable(&"pack.vent.six").seconds, 12.0)
	assert_eq(_level.get_holdable(&"pack.vent.six").most_holders, 2)


func test_light_and_ground_go_down_together_as_the_edge_is_packed() -> void:
	_set_lid(TWO, &"lid.a", LONG_AGO)
	var light: Array[float] = []
	var heat: Array[float] = []
	for packed: float in [0.0, 0.5, 1.0]:
		Story.change({&"vent.two.packed": packed})
		_vent(TWO).settle()
		light.append(_light("Vent2").light_energy)
		heat.append(_ground_heat(PATCH_TWO))
	assert_lt(light[0], 0.8, "a lid shades it at once")
	for step: int in [1, 2]:
		assert_lt(light[step], light[step - 1])
		assert_lt(heat[step], heat[step - 1])
	assert_gt(heat[2], 0.0, "not out until it is sealed")


func test_a_vent_is_dark_and_silent_once_sealed() -> void:
	_set_lid(TWO, &"lid.a", LONG_AGO)
	_seal(TWO)
	assert_true(_heard.has(&"vent_choke"))
	await wait_seconds(0.3)
	assert_gt(_light("Vent2").light_energy, 0.0, "it dies, it is not switched off")
	assert_gt(_ground_heat(PATCH_TWO), 0.0)
	await wait_seconds(FEEL.die_seconds)
	assert_almost_eq(_light("Vent2").light_energy, 0.0, 0.0001)
	assert_almost_eq(_ground_heat(PATCH_TWO), 0.0, 0.0001)
	assert_false((_vent(TWO).get_node("Fire") as LoopingSound).playing)
	assert_false((_vent(TWO).get_node("Smoke") as GPUParticles3D).emitting)
	assert_gt(_ground_heat(PATCH_OTHER), 0.0, "the others burn on")


func test_vent_five_flares_to_twice_its_glow_and_then_dies() -> void:
	_set_lid(FIVE, &"lid.a", LONG_AGO)
	assert_almost_eq(_heat_share(FIVE, FEEL.flare_up_seconds), 2.0, 0.001)
	assert_almost_eq(_heat_share(FIVE, 2.4), 2.0, 0.001, "held for a second")
	var falling: float = _heat_share(FIVE, 4.0)
	assert_between(falling, 0.1, 1.9)
	assert_almost_eq(_heat_share(FIVE, 5.5), 0.0, 0.001, "1.5 s up, 1 s held, 3 s down")
	assert_lt(_heat_share(TWO, 0.5), 1.0, "only Five does that")


func test_a_lid_that_is_set_drops_and_is_thrown_open_with_a_ring() -> void:
	_set_lid(TWO, &"lid.a")
	await wait_physics_frames(2)
	assert_false(_heard.has(&"impact_lid"), "it is still falling")
	await wait_seconds(FEEL.lid_open_seconds() + 0.3)
	assert_eq(_heard.count(&"impact_lid"), 3, "the drop and each half")
	assert_almost_eq(_loudness[_heard.find(&"impact_lid")], 0.75, 0.001)


func test_vent_six_rings_loudest_and_five_hardly() -> void:
	assert_gt(_vent(SIX).ring_loudness, _vent(TWO).ring_loudness)
	assert_gt(_vent(TWO).ring_loudness, _vent(FIVE).ring_loudness * 2.0)


func test_someone_who_comes_later_finds_it_done_and_hears_nothing() -> void:
	_set_lid(TWO, &"lid.b", LONG_AGO)
	_seal(TWO, LONG_AGO)
	_set_lid(FIVE, &"lid.c", LONG_AGO)
	Story.change({&"vent.five.packed": 0.5})
	_heard.clear()
	_enter_yard()
	assert_almost_eq(_light("Vent2").light_energy, 0.0, 0.0001)
	assert_almost_eq(_ground_heat(PATCH_TWO), 0.0, 0.0001)
	await wait_process_frames(3)
	assert_almost_eq(_lid(1).global_position, _vent(TWO).global_position, Vector3.ONE * 0.01)
	assert_almost_eq(_lid(2).global_position, _vent(FIVE).global_position, Vector3.ONE * 0.01)
	assert_eq(_clay(TWO).get_shown(), _clay(TWO).clods)
	assert_eq(_clay(FIVE).get_shown(), floori(_clay(FIVE).clods / 2.0))
	assert_eq(_lid(0).get_place().kind, LidPlace.Kind.SLEDGE)
	assert_eq(_heard.size(), 0)


## A guest is told of every change it missed, one key after another.
func test_an_old_change_told_only_now_is_not_heard_either() -> void:
	_set_lid(TWO, &"lid.a", LONG_AGO)
	_seal(TWO, LONG_AGO)
	await wait_seconds(0.5)
	assert_false(_heard.has(&"impact_lid"))
	assert_false(_heard.has(&"vent_choke"))
	assert_almost_eq(_light("Vent2").light_energy, 0.0, 0.0001)


func test_the_clay_grows_while_two_are_at_it() -> void:
	_set_lid(TWO, &"lid.a", LONG_AGO)
	_vent(TWO).settle()
	var now: float = NetManager.session_time()
	# Two of them have a quarter left: 12 s of work, 1.5 s for each.
	Story.set_hold(&"pack.vent.two", [ME, 7], now - 4.5, now + 1.5, false)
	assert_almost_eq(_vent(TWO).packed_now(), 0.75, 0.01)
	await wait_seconds(0.8)
	assert_gt(_heard.count(&"lid_pack"), 2, "every clod is heard")
	Story.change({&"vent.two.packed": 0.9})
	Story.set_hold(&"pack.vent.two", [], 0.0, 0.0, false)
	assert_almost_eq(_vent(TWO).packed_now(), 0.9, 0.001, "what was done stays done")


func test_a_lid_that_comes_off_again_lies_beside_its_vent() -> void:
	Story.change({&"step": &"lid_two"})
	_complete(&"take.lid.a")
	_complete(&"set.vent.two")
	Story.change({&"vent.two.packed": 0.5})
	Story.change({TWO: StoryState.LID_OPEN, &"vent.two.lid": &""})
	assert_eq(_lid(0).get_place().kind, LidPlace.Kind.GROUND)
	var away: float = _lid(0).global_position.distance_to(_vent(TWO).global_position)
	assert_between(away, 1.8, 2.5)
	assert_true(_may(&"take.lid.a"))
	await wait_seconds(2.5)
	assert_almost_eq(_light("Vent2").light_energy, 0.8, 0.01, "it burns again")
	assert_almost_eq(_ground_heat(PATCH_TWO), GLOW, 0.02)
	assert_gt(_clay(TWO).get_shown(), 0, "the clay that was laid is still there")
	_complete(&"take.lid.a")
	assert_true(_may(&"set.vent.two"))


func test_a_lid_put_down_lies_where_it_was_put_and_clangs() -> void:
	_complete(&"take.lid.b")
	_heard.clear()
	Story.set_carry(&"lid.b", 0, Vector3(3.0, 0.0, 5.0), 1.0)
	assert_almost_eq(_lid(1).global_position, Vector3(3.0, 0.0, 5.0), Vector3.ONE * 0.001)
	assert_eq(_heard, [&"impact_lid"] as Array[StringName])
	assert_true(_lid(1).visible)


func test_people_walk_over_a_lid_and_rounds_do_not_pass_it() -> void:
	_set_lid(TWO, &"lid.a", LONG_AGO)
	assert_eq(_lid(0).collision_layer, PhysicsLayers.HITBOX)
	assert_eq(_lid(1).collision_layer, PhysicsLayers.WORLD, "on the sledge it is in the way")
	_complete(&"take.lid.b")
	assert_eq(_lid(1).collision_layer, 0, "in someone's hands it stops nothing")
	assert_eq(SurfaceMaterial.of(_lid(0)).id, &"metal")


func test_a_covered_vent_that_names_no_lid_has_the_first_spare_one() -> void:
	var state: StoryState = StoryState.new_story(&"ch1")
	state.apply({
		TWO: StoryState.LID_LIDDED, FIVE: StoryState.LID_SET, &"vent.five.lid": &"lid.a",
	})
	assert_eq(LidPlace.vent_of(&"lid.a", state), FIVE)
	assert_eq(LidPlace.vent_of(&"lid.b", state), TWO)
	assert_eq(LidPlace.vent_of(&"lid.c", state), &"")


func test_free_roam_gets_its_vents_back_untouched() -> void:
	_set_lid(TWO, &"lid.a", LONG_AGO)
	_seal(TWO, LONG_AGO)
	_vent(TWO).settle()
	assert_almost_eq(_ground_heat(PATCH_TWO), 0.0, 0.0001)
	assert_ne(_light("Vent2").position.y, 0.7)
	var spots: PackedVector4Array = _free_ground().get_shader_parameter(&"hot_spots")
	assert_almost_eq(spots[PATCH_TWO], Vector4(-7.0, -20.0, 1.8, GLOW), Vector4.ONE * 0.0001)
	GameState.world_kind = GameState.WorldKind.FREE
	assert_null((_yard.get_node("StoryLevelLoader") as StoryLevelLoader).get_level())
	assert_null((_yard.get_node("Ground") as CSGBox3D).material_override)
	var light: OmniLight3D = _light("Vent2")
	assert_almost_eq(light.light_energy, 0.8, 0.0001)
	assert_almost_eq(light.position.y, 0.7, 0.0001)
	assert_eq(light.light_cull_mask & Lid.DRAWING_LAYER, Lid.DRAWING_LAYER)


func _free_ground() -> ShaderMaterial:
	return (_yard.get_node("Ground") as CSGBox3D).material as ShaderMaterial


func _clay(id: StringName) -> ClayRing:
	return _vent(id).get_node("Clay") as ClayRing


func _may(id: StringName) -> bool:
	return _level.get_holdable(id).is_open_to.call(ME)


## The glow of vent `id`, against an open one, `since` s after it was sealed.
func _heat_share(id: StringName, since: float) -> float:
	return VentLook.of(StoryState.LID_LIDDED, 1.0, since, _vent(id).flares, FEEL).heat


func test_tapping_at_a_lid_is_no_louder_than_holding_it() -> void:
	Story.change({&"step": &"lid_two"})
	for id: StringName in [&"take.lid.a", &"set.vent.two"]:
		var thing: Holdable = _level.get_holdable(id)
		thing.seconds = 0.3
		_heard.clear()
		for _tap: int in 20:
			Story.set_hold(id, [ME], 0.0, 0.3, false)
			Story.set_hold(id, [], 0.0, 0.0, false)
		assert_eq(_heard.count(&"lid_drag"), 1, id)
		# By the clock on the wall, as the hold has it: the first frame after a
		# level was built counts for longer than it lasts.
		var since: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() < since + 400:
			await get_tree().process_frame
		Story.set_hold(id, [ME], 0.0, 0.3, false)
		assert_eq(_heard.count(&"lid_drag"), 2, "%s, tried again later" % id)
