extends FigureCase
## The body a monster is drawn with (host, offline): it stays on the
## hitboxes it stands for in every state, its sac swells as they do, it
## flinches, breathes and lies down when it dies, it is drawn only where the
## monster is, and it is one mesh made of real materials. Its paws are in
## test_monster_paws.gd.

## The figure's head may stray this far from the hitbox that stands for it,
## m: well inside its 0.22 m radius.
const HEAD_LEEWAY: float = 0.08
## A big hit's damage, hp.
const HARD_HIT: float = 60.0
## A drawn part may differ from its hitbox's place by this once a pose has
## settled, m: the bob, the lean and the breath are on top of it.
const POSE_LEEWAY: float = 0.03


func _head_error(monster: Monster) -> float:
	var figure: MonsterFigure = _figure(monster)
	return figure.head_position().distance_to(figure.trunk.centres[MonsterPose.HEAD])


func test_at_rest_the_head_is_where_its_hitbox_is() -> void:
	var monster: Monster = _still()
	await _drive(monster, Vector3.ZERO, 0.5)
	var head: Vector3 = monster.to_local(monster.hitboxes.get_hitbox(MonsterPose.HEAD).global_position)
	assert_almost_eq(_figure(monster).head_position(), head, Vector3.ONE * 0.01)


func test_the_head_stays_on_its_hitbox_running_and_when_hit() -> void:
	var monster: Monster = _still()
	var worst: Array[float] = [0.0]
	var watch: Callable = func() -> void: worst[0] = maxf(worst[0], _head_error(monster))
	await _drive(monster, RUN, 1.5, watch)
	assert_lt(worst[0], HEAD_LEEWAY, "galloping")
	await _drive(monster, Vector3.ZERO, 1.0)
	worst[0] = 0.0
	await _drive(monster, Vector3.ZERO, 0.5, watch)
	var calm: float = worst[0]
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD]:
		monster.damageable.hit_taken.emit(HARD_HIT, &"head", direction)
		await _drive(monster, Vector3.ZERO, 0.3, watch)
	assert_gt(worst[0], calm + 0.005, "a hard hit shows")
	assert_lt(worst[0], HEAD_LEEWAY, "but moves the head no further than that")


func test_each_pose_is_drawn_where_its_hitboxes_are() -> void:
	var parts: Dictionary[int, int] = {
		MonsterPose.HEAD: MonsterBones.Bone.HEAD, MonsterPose.CHEST: MonsterBones.Bone.CHEST,
		MonsterPose.HAUNCH: MonsterBones.Bone.HAUNCH, MonsterPose.THROAT: MonsterBones.Bone.THROAT,
	}
	for wanted: Array in [
		[MonsterStateId.Id.ROAM, 0, 0.6], [MonsterStateId.Id.HOWL, 0, 0.6],
		[MonsterStateId.Id.WINDUP, MonsterFixtures.LUNGE, 0.6],
		[MonsterStateId.Id.WINDUP, MonsterFixtures.RAKE, 0.6],
		[MonsterStateId.Id.STAGGER, MonsterStateId.STAGGER_HEAVY, 0.6],
	]:
		var monster: Monster = _still()
		await _drive(monster, Vector3.ZERO, 0.3)
		monster.set_state(wanted[0], Vector3.ZERO, wanted[1])
		await _drive(monster, Vector3.ZERO, wanted[2])
		for slot: int in parts:
			var hitbox: Hitbox = monster.hitboxes.get_hitbox(slot)
			var judged: Vector3 = monster.to_local(hitbox.global_position)
			var drawn: Transform3D = _bone(monster, parts[slot])
			var what: String = "state %d, part %d" % [wanted[0], slot]
			assert_almost_eq(drawn.origin, judged, Vector3.ONE * POSE_LEEWAY, what)
			if slot == MonsterPose.THROAT:
				var shape: SphereShape3D = _sphere(hitbox)
				assert_almost_eq(drawn.basis.get_scale().x, shape.radius, 0.02, "its sac's size")
		monster.queue_free()


func _sphere(hitbox: Hitbox) -> SphereShape3D:
	return hitbox.find_children("*", "CollisionShape3D", true, false)[0].shape


func test_its_chest_heaves_except_while_it_holds_its_breath() -> void:
	var monster: Monster = _still()
	var sizes: Array[float] = []
	var watch: Callable = func() -> void:
		sizes.append(_bone(monster, MonsterBones.Bone.CHEST).basis.get_scale().x)
	watch_signals(_figure(monster))
	await _drive(monster, Vector3.ZERO, 4.0, watch)
	assert_gt(sizes.max() - sizes.min(), 0.01, "breathing")
	assert_signal_emitted(_figure(monster), "breathed_out")
	monster.set_state(MonsterStateId.Id.WINDUP, Vector3.FORWARD, MonsterFixtures.LUNGE)
	await _drive(monster, Vector3.ZERO, 0.1)
	sizes.clear()
	await _drive(monster, Vector3.ZERO, 0.8, watch)
	assert_almost_eq(sizes.max() - sizes.min(), 0.0, 0.0001, "holding its breath")


func test_it_is_drawn_between_ticks() -> void:
	var monster: Monster = _still()
	await _drive(monster, RUN, 1.0)
	var view: MonsterView = _figure(monster)._view
	var between: Array[int] = [0]
	await _drive(monster, RUN, 1.0, func() -> void:
		_figure(monster)._process(0.001)
		var share: float = Engine.get_physics_interpolation_fraction()
		var wanted: Vector3 = (view._before[0] as Vector3).lerp(view._after[0] as Vector3, share)
		var drawn: Vector3 = WorldOrigin.to_world(_figure(monster).global_position)
		between[0] += int(drawn.distance_to(wanted) < 0.001))
	assert_eq(between[0], Engine.physics_ticks_per_second, "part of the way from tick to tick")
	assert_gt((view._after[0] as Vector3).distance_to(view._before[0] as Vector3), 0.05)


## It moves by itself, so a figure left behind would stand wherever the local
## origin put it.
func test_too_far_off_to_draw_it_is_not_seen_at_all() -> void:
	var camera: Camera3D = Camera3D.new()
	_world.add_child(camera)
	camera.global_position = WorldOrigin.to_local(STAND_AT + Vector3(400.0, 2.0, 0.0))
	camera.make_current()
	var monster: Monster = _still()
	assert_false(_figure(monster).visible, "never placed yet")
	await _drive(monster, Vector3.ZERO, 0.2)
	assert_false(_figure(monster).is_visible_in_tree(), "far off")
	camera.global_position = WorldOrigin.to_local(STAND_AT + Vector3(20.0, 2.0, 0.0))
	await _drive(monster, Vector3.ZERO, 0.2)
	assert_true(_figure(monster).is_visible_in_tree(), "near")
	var off: float = _figure(monster).global_position.distance_to(monster.global_position)
	assert_lt(off, 0.05, "and where the monster is")


func test_a_dead_body_lies_on_the_ground() -> void:
	var monster: Monster = _still()
	await _drive(monster, Vector3.ZERO, 0.3)
	monster.damageable.set_health(0.0)
	await wait_seconds(monster.archetype.collapse_seconds + 0.4)
	for bone: int in [MonsterBones.Bone.CHEST, MonsterBones.Bone.HAUNCH, MonsterBones.Bone.HEAD]:
		var height: float = _bone(monster, bone).origin.y
		assert_between(height, 0.05, 0.45, "bone %d is down" % bone)
	for leg: int in MonsterGait.LEGS:
		var paw: Vector3 = _bone(monster, MonsterBones.leg_bone(leg, MonsterBones.Part.PAW)).origin
		assert_between(paw.y, 0.0, 0.3, "paw %d lies with it" % leg)
		assert_gt(absf(paw.x), 0.3, "out to the side it fell on")


func test_it_is_one_skinned_mesh_shared_by_every_monster() -> void:
	var first: Array[Node] = _figure(_still()).find_children("*", "MeshInstance3D", true, false)
	var second: Array[Node] = _figure(_still()).find_children("*", "MeshInstance3D", true, false)
	assert_eq(first.size(), 1)
	var body: MeshInstance3D = first[0]
	assert_eq(body.mesh, (second[0] as MeshInstance3D).mesh, "built once")
	assert_eq(body.mesh.get_surface_count(), 5, "a draw for each thing it is covered in")
	assert_gt(body.visibility_range_end, 0.0, "and it has a distance it stops being drawn")
	for surface: int in body.mesh.get_surface_count():
		var material: BaseMaterial3D = body.mesh.surface_get_material(surface)
		assert_not_null(material)
		assert_false(material.emission_enabled, "nothing on it glows")


func test_a_level_builds_the_body_before_any_monster_needs_it() -> void:
	var settings: MonsterFigureSettings = load("res://src/enemies/archetypes/ashmaw_figure.tres")
	settings.built.clear()
	var packs: MonsterPacks = MonsterPacks.new()
	packs.sync = EnemySync.new()
	add_child_autofree(packs.sync)
	add_child_autofree(packs)
	assert_eq(settings.built.size(), 1)
