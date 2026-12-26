extends GutTest
## What the wind moves in the open land: that it moves the same on every
## peer, only near the eye, stays within the shape that is solid, keeps still
## where the story listens, and is quiet company.

const AIR: AirSettings = preload("res://src/world/scenery/air/default_air.tres")
const RULES: SceneryRules = preload("res://src/world/scenery/default_scenery_rules.tres")
const YARD: SceneryArrangement = preload("res://src/world/yard/yard_plan.tres")
const VENT_FIVE: Vector2 = Vector2(1.0, 11.0)
const PEG: Vector2 = Vector2(-4.0, -28.0)
const FARM: Vector2 = Vector2(-620.0, -600.0)
const FAR_OUT: Vector3 = Vector3(5000.0, 0.0, 5000.0)
## Solids stay where they are: nothing swings further off them than this, m.
const STRAYS: float = 0.35

## The same as AIR: a constant's list cannot be walked through.
var _air: AirSettings = AIR
var _heard: Array[SoundSet] = []


func before_each() -> void:
	_heard.clear()
	AirVoices._last_at = -INF


func test_every_rule_is_about_a_module_there_is_and_sounds() -> void:
	for rule: AirRule in _air.rules:
		assert_true(SceneryKit.has(rule.module), rule.module)
		assert_true(rule.tune.casts in SceneryMaterials.ids(), rule.module)
		var sound: SoundSet = rule.tune.sound
		assert_eq(sound.get_problems(), PackedStringArray(), rule.module)
		assert_eq(sound.hearing_radius, 0.0, "no animal hears the wind's things")
		for layer: SoundLayer in sound.layers:
			assert_gte(layer.streams.size(), SoundSet.MIN_VARIATIONS)
			assert_gt(layer.pitch_variation_semitones, 0.0)
			assert_gt(layer.volume_variation_db, 0.0)
			assert_lte(layer.max_distance, 100.0)


func test_nothing_moves_or_sounds_where_the_story_listens() -> void:
	for place: Vector2 in [VENT_FIVE, PEG, FARM]:
		for degrees: int in range(0, 360, 30):
			for away: float in [0.0, 30.0, 59.0]:
				var at: Vector2 = place + Vector2.from_angle(deg_to_rad(degrees)) * away
				for rule: AirRule in _air.rules:
					var piece: SceneryPiece = SceneryPiece.make(rule.module, Transform3D.IDENTITY)
					var where: Transform3D = Transform3D(Basis.IDENTITY, Vector3(at.x, 14.0, at.y))
					assert_null(AirMovers.rule_for(piece, where, AIR))


func test_the_yard_has_a_few_things_that_move_and_none_near_the_listeners() -> void:
	var movers: Array[AirMover] = _movers(YARD.pieces(), Transform3D.IDENTITY).movers()
	assert_between(movers.size(), 3, 8)
	for mover: AirMover in movers:
		for place: Vector2 in [VENT_FIVE, PEG]:
			assert_gt(mover.place.distance_to(place), 60.0, mover.name)


func test_a_wheel_that_lies_in_the_grass_does_not_turn() -> void:
	var down: SceneryPiece = SceneryPiece.make(
		&"pump_wheel", Transform3D(Basis(Vector3.RIGHT, deg_to_rad(66.0)), Vector3.ZERO)
	)
	assert_null(AirMovers.rule_for(down, Transform3D(Basis.IDENTITY, FAR_OUT), AIR))


func test_two_peers_see_the_same_however_they_got_there() -> void:
	for rule: AirRule in _air.rules:
		var one: AirMover = _movers([_piece(rule)], _far_out()).movers()[0]
		var other: AirMover = _movers([_piece(rule)], _far_out()).movers()[0]
		for step: int in 300:
			one.pose_at(400.0 + step * 0.1)
		one.pose_at(500.0)
		other.pose_at(500.0)
		assert_eq(one.transform, other.transform, rule.module)
		assert_eq(one.beats_at(500.0), other.beats_at(500.0))
		if one is TurningWheel:
			assert_eq((one as TurningWheel).wheel.rotation, (other as TurningWheel).wheel.rotation)


func test_what_is_solid_strays_little_from_where_it_is_solid() -> void:
	for rule: AirRule in _air.rules.filter(func(any: AirRule) -> bool:
		return any.mover == AirRule.Mover.SWAYING):
		var piece: SceneryPiece = _piece(rule)
		var mover: AirMover = _movers([piece], _far_out()).movers()[0]
		var at_rest: Transform3D = AirMaking.frame(piece, rule)
		var most: float = 0.0
		for step: int in 3000:
			mover.pose_at(step * 0.1)
			for solid: ScenerySolid in SceneryKit.solids(piece):
				var gone: Transform3D = mover.transform * at_rest.affine_inverse()
				for corner: int in 8:
					var point: Vector3 = solid.at * (AABB(-solid.half, solid.half * 2.0).get_endpoint(corner))
					most = maxf(most, point.distance_to(gone * point))
		assert_between(most, 0.03, STRAYS, rule.module)


func test_the_wheel_hangs_back_once_a_turn_and_never_turns_back() -> void:
	var last: float = 0.0
	var slowest: float = 1.0
	var fastest: float = 0.0
	for step: int in range(1, 101):
		var turned: float = TurningWheel.turned_by(step * 0.00999, 0.8)
		slowest = minf(slowest, turned - last)
		fastest = maxf(fastest, turned - last)
		last = turned
	assert_gt(slowest, 0.0)
	assert_gt(fastest, slowest * 4.0)


func test_a_loose_sheet_lies_still_in_a_light_wind_and_falls_shut() -> void:
	var tune: AirMoverTune = _rule(&"truss").tune
	assert_eq(LooseRoofSheet.lift_at(3.3, tune.lifts_from, 0.2, tune), 0.0)
	var most: float = 0.0
	for step: int in 500:
		var lifted: float = LooseRoofSheet.lift_at(step * 0.01, 1.0, 0.0, tune)
		assert_gte(lifted, 0.0)
		most = maxf(most, lifted)
	assert_between(most, tune.degrees * 0.5, tune.degrees)
	assert_almost_eq(LooseRoofSheet.lift_at(tune.period * 0.9999, 1.0, 0.0, tune), 0.0, 0.05)


func test_cloth_never_goes_further_than_it_hangs() -> void:
	var rest: PackedVector3Array = [Vector3.ZERO, Vector3(0.4, -1.0, 0.0), Vector3(0.7, -2.0, 0.1)]
	for step: int in 300:
		var blown: PackedVector3Array = FlappingCloth.blown(
			rest, [0.0, 1.0, 2.0], Vector3.BACK, 1.0, step * 0.1, 0.8
		)
		assert_eq(blown[0], rest[0], "tied")
		for index: int in rest.size():
			assert_true(blown[index].is_finite())
			assert_lte(blown[index].distance_to(rest[index]), absf(rest[index].y) * 1.3 + 0.001)


func test_only_what_is_near_the_eye_works() -> void:
	var air: Air = add_child_autofree(Air.new())
	assert_false(air.is_processing(), "nothing at all without a screen")
	var place: AirMovers = _movers([_piece(_rule(&"gate"))], _far_out())
	assert_false(place.is_processing(), "before anybody has looked")
	var at: Vector3 = place.movers()[0].global_position
	air.look_from(at + Vector3.RIGHT * (AIR.moves_to - 5.0))
	assert_true(place.is_processing())
	air.look_from(at + Vector3.RIGHT * (AIR.moves_to + 5.0))
	assert_false(place.is_processing())
	place.let_go()
	air.look_from(at)
	assert_false(place.is_processing(), "nothing there any more")


func test_sounds_come_from_the_motion_and_are_rare() -> void:
	var on_noise: Callable = func(sound: SoundSet, _at: Vector3, _loud: float, _by: int) -> void:
		_heard.append(sound)
	EventBus.noise_made.connect(on_noise)
	var movers: Array[AirMover] = []
	for rule: AirRule in _air.rules:
		movers.append_array(_movers([_piece(rule)], _far_out()).movers())
	var last: float = -INF
	var closest: float = INF
	for step: int in 60 * 300:
		var now: float = step / 60.0
		for mover: AirMover in movers:
			if mover.is_heard(now, AIR.longest_frame) and AirVoices.may_sound(now, AIR.least_gap):
				assert_gt(mover.loudness_at(now), 0.0)
				mover.make_sound(now)
				closest = minf(closest, now - last)
				last = now
	EventBus.noise_made.disconnect(on_noise)
	assert_gte(closest, AIR.least_gap)
	gut.p("%d sounds in five minutes beside one of each" % _heard.size())
	assert_between(_heard.size(), 6, 40)


func test_a_hidden_window_is_not_followed_by_a_clatter() -> void:
	var mover: AirMover = _movers([_piece(_rule(&"gate"))], _far_out()).movers()[0]
	mover.is_heard(10.0, AIR.longest_frame)
	assert_false(mover.is_heard(200.0, AIR.longest_frame))


func test_the_joined_mesh_leaves_out_what_moves_near_by_only() -> void:
	var wheel: SceneryPiece = _piece(_rule(&"pump_wheel"))
	var still: SiteMesh = SiteMesh.new([wheel])
	still.moving = [wheel]
	still.finish()
	assert_true(still.near_meshes().is_empty())
	assert_null(still.shadow_mesh())
	assert_not_null(still.far_mesh())


func test_each_is_a_few_draws() -> void:
	for rule: AirRule in _air.rules:
		var mover: AirMover = _movers([_piece(rule)], _far_out()).movers()[0]
		var figures: Array[Node] = mover.find_children("*", "MeshInstance3D", true, false)
		assert_between(figures.size(), 1, 4, rule.module)
		var casting: int = 0
		for figure: MeshInstance3D in figures:
			casting += int(figure.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert_gt(figure.visibility_range_end, 0.0)
		assert_between(casting, 1, 2, rule.module)
		assert_eq(mover.find_children("*", "CollisionObject3D", true, false).size(), 0)


func _movers(pieces: Array[SceneryPiece], at: Transform3D) -> AirMovers:
	var place: AirMovers = AirMovers.new()
	place.transform = at
	add_child_autofree(place)
	place.take(pieces, 200.0)
	return place


func _rule(module: StringName) -> AirRule:
	for rule: AirRule in _air.rules:
		if rule.module == module:
			return rule
	return null


func _piece(rule: AirRule) -> SceneryPiece:
	return SceneryPiece.make(
		rule.module, Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.0, 0.5, 2.0))
	)


func _far_out() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 1.1), FAR_OUT)
