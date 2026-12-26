extends StoryLevelCase
## The Standing Men in the fields, in the real level: they follow the story
## both ways, stay down until somebody stands them up, and leave no mark on
## Chapter 1. And who keeps what they may be shot for.

const PLACES: ChapterPlaces = preload("res://src/story/content/ch2/places.tres")
const FIELD_FEEL: FieldMarkerFeel = preload("res://src/story/props/field_marker_feel.tres")
## What one man may be made of, and what is small on him is not drawn from
## further than this, m.
const MAN_TRIANGLES: int = 3500
const SMALL_TO: float = 45.0
## Who let go and takes hold again is heard by then, s.
const HEARD_AGAIN_IN: float = 0.4


func _man(id: StringName) -> FieldMarker:
	for node: Node in _level.get_node("FieldMen").get_children():
		if node is FieldMarker and (node as FieldMarker).man == id:
			return node as FieldMarker
	return null


## As the step `walk_out` begins.
func _begin_chapter_two() -> void:
	var changes: Dictionary = {
		StoryState.CHAPTER: &"ch2", StoryState.STEP: &"walk_out", &"note.tag": &"unread",
		&"coat": &"unseen", &"tin": &"silent",
	}
	for man: StringName in PLACES.men:
		changes[man] = &"down" if man == &"man.three" else &"up"
	Story.change(changes)


func _fell(man: FieldMarker, way: Vector3 = Vector3.RIGHT) -> void:
	var damageable: Damageable = man.drone.get_damageable()
	Combat.damage_target(damageable.target_id, damageable.health, &"body", ME, way)


func _head(man: FieldMarker) -> Vector3:
	return man.drone.get_figure().get_node("Head").global_position - man.global_position


func test_they_stand_where_the_chapter_has_them_each_with_a_name_of_its_own() -> void:
	var ids: Dictionary[int, bool] = {}
	for id: StringName in PLACES.men:
		var man: FieldMarker = _man(id)
		assert_not_null(man, id)
		assert_lt(WorldOrigin.to_world(man.global_position).distance_to(PLACES.at[id]), 0.01, id)
		assert_eq(man.drone.get_damageable().target_id, maxi(hash("field " + id), 1))
		ids[man.drone.get_damageable().target_id] = true
		assert_eq(_level.get_holdable(StringName("raise." + String(id).get_slice(".", 1))) != null, true)
	assert_eq(ids.size(), PLACES.men.size())


func test_a_man_is_no_heavier_than_he_looks() -> void:
	var all: int = 0
	var seen_far: int = 0
	for node: Node in _man(&"man.five").drone.get_figure().find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part is JoinedShadow:
			continue
		var triangles: int = part.mesh.get_faces().size() / 3
		all += triangles
		var ends: float = part.visibility_range_end + part.visibility_range_end_margin
		seen_far += triangles if part.visibility_range_end <= 0.0 or ends > SMALL_TO else 0
	gut.p("a Standing Man: %d triangles, %d beyond %d m" % [all, seen_far, int(SMALL_TO)])
	assert_lt(all, MAN_TRIANGLES)
	assert_lt(seen_far, all)


## Out in the fields his small parts end; the drones of free roam are drawn whole
## at any distance, as they always were. Three parts that lie close on others
## cast no shadow on either.
func test_only_out_in_the_fields_does_he_lose_his_small_parts() -> void:
	var marker: DroneFigure = _man(&"man.five").drone.get_figure()
	var drone: Node = load("res://src/enemies/drone_figure.tscn").instantiate()
	autofree(drone)
	for part: String in ["BaseRing", "Belt", "EyeBand", "Fin"]:
		var afield: MeshInstance3D = marker.get_node(NodePath(part))
		var at_home: MeshInstance3D = drone.get_node(NodePath(part))
		assert_gt(afield.visibility_range_end, 0.0, part)
		assert_eq(at_home.visibility_range_end, 0.0, part)
		var casts: bool = at_home.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		assert_eq(casts, part == "Fin", part)


func test_they_are_signs_and_not_targets_no_bar_hangs_over_them() -> void:
	_begin_chapter_two()
	for id: StringName in PLACES.men:
		var figure: DroneFigure = _man(id).drone.get_figure()
		assert_false((figure.get_node(^"HealthBar") as Node3D).visible, id)
	_fell(_man(&"man.two"))
	Story.change({&"man.two": &"up"})
	assert_true(_man(&"man.two").is_standing())
	assert_false((_man(&"man.two").drone.get_figure().get_node(^"HealthBar") as Node3D).visible, "nor after")


func test_in_chapter_one_nothing_is_written_and_he_gets_up_by_himself() -> void:
	var before: Dictionary = Story.state.values.duplicate()
	var man: FieldMarker = _man(&"man.two")
	_fell(man)
	assert_false(man.is_standing())
	assert_false((_level.get_holdable(&"raise.two").is_open_to as Callable).call(ME))
	assert_eq(Story.state.values, before)
	assert_between((man.drone.get_node("RespawnTimer") as Timer).time_left, 1.9, 6.0)


func test_as_chapter_two_begins_all_stand_and_the_third_lies_without_a_sound() -> void:
	_fell(_man(&"man.two"))
	await wait_seconds(0.2)
	_heard.clear()
	_begin_chapter_two()
	for id: StringName in PLACES.men:
		assert_eq(_man(id).is_standing(), id != &"man.three", id)
	var fallen: FieldMarker = _man(&"man.three")
	assert_lt(_head(fallen).y, 0.9, "he lies")
	assert_lt(_head(fallen).normalized().dot(Vector3.UP), 0.4)
	assert_false(fallen.drone.get_hum().playing)
	assert_true(fallen.drone.get_figure().visible)
	assert_false(_heard.has(&"standing_man_fall"))
	assert_false(_heard.has(&"drone_down"))
	assert_true((_level.get_holdable(&"raise.three").is_open_to as Callable).call(ME))
	assert_false((_level.get_holdable(&"raise.two").is_open_to as Callable).call(ME))


func test_shot_down_he_topples_and_stays_down_until_he_is_stood_up() -> void:
	_begin_chapter_two()
	var man: FieldMarker = _man(&"man.one")
	_fell(man, Vector3(1.0, -0.2, 0.0))
	assert_eq(Story.state.flag(&"man.one"), &"down")
	assert_true((man.drone.get_node("RespawnTimer") as Timer).is_stopped())
	await wait_seconds(1.7)
	assert_gt(_head(man).x, 1.2, "the way the round went")
	assert_eq(_heard.count(&"standing_man_fall"), 1)
	_heard.clear()
	_complete(&"raise.one")
	assert_eq(Story.state.flag(&"man.one"), &"up")
	assert_true(man.is_standing())
	assert_true(man.drone.get_hum().playing)
	assert_eq(_heard.count(&"marker_raise"), 1)
	await wait_seconds(1.3)
	assert_almost_eq(_head(man).y, 1.6, 0.01)


func test_he_comes_up_with_the_hands_that_lift_him_and_falls_when_let_go() -> void:
	_begin_chapter_two()
	var man: FieldMarker = _man(&"man.three")
	var lying: float = man.get_angle()
	var now: float = NetManager.session_time()
	Story.set_hold(&"raise.three", [ME], now, now + FIELD_FEEL.raise_seconds, false)
	await wait_seconds(1.6)
	assert_between(man.get_angle(), 0.1, lying * 0.8)
	(_level.get_holdable(&"raise.three").keep_progress as Callable).call(0.6)
	Story.set_hold(&"raise.three", [], 0.0, 0.0, false)
	await wait_seconds(1.5)
	assert_almost_eq(man.get_angle(), lying, 0.01)
	assert_almost_eq(man.raised_now(), 0.6, 0.001, "what was done is kept")
	assert_eq(_heard.count(&"standing_man_fall"), 1)
	assert_false(man.is_standing())


## Heard from the moment the hands take him, once however often E is tapped
## and however many lift, and over as he stands; his foot goes in then.
func test_the_lifting_is_heard_as_he_comes_up() -> void:
	_begin_chapter_two()
	var cut: Array[StringName] = []
	var note_cut: Callable = func(sound: SoundSet, _at: Vector3) -> void: cut.append(sound.id)
	EventBus.noise_cut.connect(note_cut)
	var now: float = NetManager.session_time()
	_take(PackedInt32Array([ME]), 1.0)
	assert_eq(_heard.count(&"marker_lift"), 1, "as the hands take him")
	_take(PackedInt32Array([ME, 77]), 0.4)
	await wait_seconds(0.3)
	assert_eq(_heard.count(&"marker_lift"), 1, "whoever joins in begins nothing anew")
	assert_eq(_heard.count(&"marker_raise"), 0, "he does not stand yet")
	assert_eq(cut.count(&"marker_lift"), 0)
	Story.set_hold(&"raise.three", PackedInt32Array([ME, 77]), now, now, true)
	assert_eq(cut.count(&"marker_lift"), 1, "two are done before the sound is")
	assert_eq(_heard.count(&"marker_raise"), 1)
	EventBus.noise_cut.disconnect(note_cut)


func test_he_is_not_lifted_in_silence_by_who_let_go_and_took_hold_again() -> void:
	_begin_chapter_two()
	for tap: int in 3:
		_take(PackedInt32Array([ME]), 1.0)
		Story.set_hold(&"raise.three", [], 0.0, 0.0, false)
	assert_eq(_heard.count(&"marker_lift"), 1, "tapping E is no louder")
	_take(PackedInt32Array([ME]), 1.0)
	# By the clock on the wall, as the hold has it: the first frame after a
	# level was built counts for longer than it lasts.
	var since: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < since + roundi(HEARD_AGAIN_IN * 1000.0):
		await get_tree().process_frame
	assert_eq(_heard.count(&"marker_lift"), 2, "but holding it is heard")
	await wait_seconds(0.5)
	assert_eq(_heard.count(&"marker_lift"), 2, "once")


## `hands` lift the third man, who is up after `share` of a lift.
func _take(hands: PackedInt32Array, share: float) -> void:
	var now: float = NetManager.session_time()
	Story.set_hold(&"raise.three", hands, now, now + FIELD_FEEL.raise_seconds * share, false)


func test_whoever_comes_later_finds_each_as_the_story_has_him() -> void:
	_begin_chapter_two()
	_fell(_man(&"man.five"), Vector3.BACK)
	_complete(&"raise.three")
	_heard.clear()
	_enter_yard()
	for id: StringName in PLACES.men:
		assert_eq(_man(id).is_standing(), id != &"man.five", id)
	assert_gt(_head(_man(&"man.five")).z, 1.0, "he lies as he fell")
	assert_eq(_heard.size(), 0)


## A guest is told of the story and of the men's health one after the other,
## and changes neither itself: it only shows them.
func test_told_down_he_lies_and_told_up_he_waits_for_the_host() -> void:
	_begin_chapter_two()
	var man: FieldMarker = _man(&"man.four")
	Story.change({&"man.four": &"down"})
	assert_false(man.is_standing())
	Story.change({&"man.four": &"up"})
	assert_true(man.is_standing())


## Combat tells a newcomer his health before the story says which way he fell.
func test_told_of_his_health_first_he_still_lies_as_he_fell() -> void:
	_begin_chapter_two()
	var man: FieldMarker = _man(&"man.two")
	var hold: Holdable = _level.get_holdable(&"raise.two")
	_heard.clear()
	man.drone.get_damageable().catch_up(0.0)
	Story.change({&"man.two": &"down", &"man.two.lies": Vector3.BACK})
	assert_gt(_head(man).z, 1.0, "his head")
	assert_almost_eq(hold.global_position.z - man.global_position.z, FIELD_FEEL.hold_along, 0.01, "the hold")
	assert_eq(man.get_angle(), man._topple.lying, "nothing falls")
	assert_false(_heard.has(&"standing_man_fall"))


## A friend may stand where his foot is. Nobody is moved: he is solid once
## they have stepped away. Rounds meet him at once.
func test_standing_up_he_throws_nobody_aside() -> void:
	_begin_chapter_two()
	var man: FieldMarker = _man(&"man.one")
	var ground: StaticBody3D = StaticBody3D.new()
	var under: CollisionShape3D = CollisionShape3D.new()
	under.shape = BoxShape3D.new()
	(under.shape as BoxShape3D).size = Vector3(8.0, 1.0, 8.0)
	ground.add_child(under)
	add_child_autofree(ground)
	ground.global_position = man.global_position + Vector3.DOWN * 0.5
	for off: float in [0.0, 0.1, 0.3]:
		Story.change({&"man.one": &"down"})
		var player: Player = preload("res://src/player/player.tscn").instantiate()
		player.position = man.global_position + Vector3(off, 0.05, 0.0)
		add_child_autofree(player)
		await wait_physics_frames(20)
		assert_almost_eq(player.global_position.y, man.global_position.y, 0.05, "on the ground")
		var before: Vector3 = player.global_position
		var worst: float = 0.0
		_complete(&"raise.one")
		assert_true(man.is_standing())
		for tick: int in 20:
			await get_tree().physics_frame
			worst = maxf(worst, player.global_position.distance_to(before))
			before = player.global_position
		assert_lt(worst, 0.1, "%.1f m from his foot: %.2f m in one tick" % [off, worst])
		assert_eq(man.drone.collision_layer, 0, "not solid yet")
		player.place(WorldOrigin.to_world(man.global_position + Vector3(1.5, 0.05, 0.0)))
		await wait_physics_frames(4)
		assert_eq(man.drone.collision_layer, PhysicsLayers.ENEMY_BODY, "and then he is")
		player.free()


func test_the_last_man_is_silent_until_the_wind_and_one_hums_low() -> void:
	_begin_chapter_two()
	assert_false(_man(&"man.on").drone.get_hum().playing)
	assert_true(_man(&"man.ledge").drone.get_hum().playing)
	Story.change({&"cue.wind": StoryCue.FIRED})
	assert_true(_man(&"man.on").drone.get_hum().playing)
	assert_eq(_man(&"man.tag").drone.get_hum().max_distance, FIELD_FEEL.short_reach)
	assert_eq(_man(&"man.on").drone.get_hum().max_distance, FIELD_FEEL.hum_reach)
