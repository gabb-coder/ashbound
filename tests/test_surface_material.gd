extends GutTest

const SURFACES: Array[StringName] = [&"flesh", &"armor", &"dirt", &"stone", &"metal", &"wood"]
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")
const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")

var _effects: ImpactEffects


func before_each() -> void:
	_effects = ImpactEffects.new()
	add_child_autofree(_effects)


func after_each() -> void:
	for child: Node in get_tree().root.get_children():
		if child is ImpactBurst:
			child.free()


func _load(id: StringName) -> SurfaceMaterial:
	return load("res://src/world/surfaces/%s.tres" % id)


func _hit(collider: Node3D, position: Vector3, normal: Vector3) -> HitscanResult:
	var hit: HitscanResult = HitscanResult.new()
	hit.did_hit = true
	hit.collider = collider
	hit.end_position = position
	hit.normal = normal
	return hit


func test_every_surface_has_its_own_burst_sound_and_share_of_the_blow() -> void:
	var bursts: Dictionary[String, bool] = {}
	for id: StringName in SURFACES:
		var surface: SurfaceMaterial = _load(id)
		assert_eq(surface.id, id)
		assert_not_null(surface.impact_scene, "%s throws something" % id)
		assert_not_null(surface.impact_sound, "%s has a sound" % id)
		assert_between(surface.impulse_share, 0.0, 1.0)
		bursts[surface.impact_scene.resource_path] = true
		var burst: ImpactBurst = surface.impact_scene.instantiate()
		assert_gt(burst.get_children().filter(_is_particles).size(), 0)
		burst.free()
	assert_eq(bursts.size(), SURFACES.size(), "no two surfaces share a burst")


func _is_particles(node: Node) -> bool:
	return node is GPUParticles3D


func test_a_tag_covers_the_node_and_everything_below_it() -> void:
	var parent: Node3D = Node3D.new()
	var child: StaticBody3D = StaticBody3D.new()
	var tagged_child: StaticBody3D = StaticBody3D.new()
	parent.add_child(child)
	parent.add_child(tagged_child)
	add_child_autofree(parent)
	parent.set_meta(SurfaceMaterial.META_KEY, STONE)
	tagged_child.set_meta(SurfaceMaterial.META_KEY, WOOD)
	assert_eq(SurfaceMaterial.of(parent), STONE)
	assert_eq(SurfaceMaterial.of(child), STONE)
	assert_eq(SurfaceMaterial.of(tagged_child), WOOD, "the nearest tag wins")


func test_an_untagged_collider_has_no_surface() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child_autofree(body)
	assert_null(SurfaceMaterial.of(body))
	assert_null(SurfaceMaterial.of(null))


func test_a_hitbox_carries_its_own_surface() -> void:
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	var damageable: Damageable = dummy.get_node("Damageable")
	assert_eq(SurfaceMaterial.of(damageable.get_hitboxes(&"body")[0]).id, &"armor")
	assert_eq(SurfaceMaterial.of(damageable.get_hitboxes(&"head")[0]).id, &"metal")


func test_everything_a_round_can_strike_in_the_sandbox_has_a_surface() -> void:
	var sandbox: Node3D = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	var untagged: Array[String] = []
	var seen: Dictionary[StringName, bool] = {}
	for node: Node in sandbox.find_children("*", "", true, false):
		var strikable: bool = (
			(node is CSGShape3D and node.use_collision)
			or (node is CollisionObject3D and node.collision_layer & PhysicsLayers.HITSCAN_MASK)
		)
		if not strikable:
			continue
		var surface: SurfaceMaterial = SurfaceMaterial.of(node)
		if surface == null:
			untagged.append(String(sandbox.get_path_to(node)))
		else:
			seen[surface.id] = true
	assert_eq(untagged, [] as Array[String])
	for id: StringName in [&"dirt", &"stone", &"wood", &"metal", &"armor"]:
		assert_true(seen.has(id), "the sandbox has %s to shoot at" % id)


func test_a_strike_leaves_the_surfaces_mark_on_what_was_struck() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	add_child_autofree(wall)
	var at: Vector3 = Vector3(1.0, 2.0, -3.0)
	_effects.uses_decals = true
	_effects.show_impact(_hit(wall, at, Vector3.BACK), Vector3.FORWARD * 800.0, RIFLE)
	assert_eq(_effects.get_decal_count(), 1)
	var decal: Decal = wall.get_child(0)
	assert_almost_eq(decal.global_position, at, Vector3.ONE * 0.001)
	assert_almost_eq(decal.global_basis.y, Vector3.BACK, Vector3.ONE * 0.001, "facing out")
	assert_almost_eq(decal.size.x, STONE.decal_size, 0.0001)
	assert_eq(decal.texture_albedo, STONE.decal_texture)


func test_a_renderer_without_decals_draws_the_mark_on_a_sheet() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	add_child_autofree(wall)
	var at: Vector3 = Vector3(1.0, 2.0, -3.0)
	_effects.uses_decals = false
	_effects.decal_fade_seconds = 0.05
	_effects.show_impact(_hit(wall, at, Vector3.BACK), Vector3.FORWARD * 800.0, RIFLE)
	assert_eq(_effects.get_decal_count(), 1)
	var mark: ImpactMark = wall.get_child(0)
	assert_almost_eq(mark.global_position, at, Vector3.ONE * 0.001)
	assert_almost_eq(mark.global_basis.y, Vector3.BACK, Vector3.ONE * 0.001, "facing out")
	var box: AABB = mark.get_aabb()
	assert_almost_eq(box.size.x, STONE.decal_size, 0.0001)
	assert_between(box.position.y, 0.001, 0.01, "just off the wall")
	var look: BaseMaterial3D = mark.material_override
	assert_eq(look.albedo_texture, STONE.decal_texture)
	mark.amount = 0.25
	assert_almost_eq(look.albedo_color.a, 0.25, 0.001, "and it can fade")


func test_dust_keeps_its_soft_edge_only_where_the_renderer_can_draw_it() -> void:
	var scene: PackedScene = load("res://src/weapons/impacts/dirt_impact.tscn")
	for hardens: bool in [false, true]:
		var burst: ImpactBurst = scene.instantiate()
		burst.hardens = hardens
		var soft: int = 0
		add_child_autofree(burst)
		for layer: Node in burst.find_children("*", "GPUParticles3D"):
			var look: Material = (layer as GPUParticles3D).draw_pass_1.surface_get_material(0)
			soft += int((look as BaseMaterial3D).proximity_fade_enabled)
		assert_eq(soft, 0 if hardens else 1)
		if hardens:
			_soften(burst)


## What a burst hardens is shared: the tests after this get it as it was.
func _soften(burst: ImpactBurst) -> void:
	var dust: GPUParticles3D = burst.get_node(^"Dust")
	(dust.draw_pass_1.surface_get_material(0) as BaseMaterial3D).proximity_fade_enabled = true


func test_only_so_many_marks_are_kept() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	add_child_autofree(wall)
	_effects.max_decals = 3
	_effects.uses_decals = true
	for shot: int in 5:
		var at: Vector3 = Vector3(float(shot), 0.0, 0.0)
		_effects.show_impact(_hit(wall, at, Vector3.UP), Vector3.DOWN * 800.0, RIFLE)
	assert_eq(_effects.get_decal_count(), 3)
	await wait_process_frames(2)
	var kept: Array[float] = []
	for child: Node in wall.get_children():
		kept.append((child as Decal).position.x)
	assert_eq(kept, [2.0, 3.0, 4.0] as Array[float], "the oldest go first")


func test_a_slower_round_throws_less_debris() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	add_child_autofree(wall)
	var hit: HitscanResult = _hit(wall, Vector3.ZERO, Vector3.UP)
	_effects.show_impact(hit, Vector3.DOWN * RIFLE.muzzle_velocity, RIFLE)
	_effects.show_impact(hit, Vector3.DOWN * RIFLE.muzzle_velocity * 0.5, RIFLE)
	_effects.show_impact(hit, Vector3.DOWN * 1.0, RIFLE)
	var strengths: Array[float] = []
	for child: Node in get_tree().root.get_children():
		if child is ImpactBurst:
			strengths.append(child.strength)
	assert_eq(strengths, [1.0, 0.5, _effects.weakest_burst] as Array[float])


func test_a_strike_pushes_a_loose_body_by_the_surfaces_share_of_the_rounds_momentum() -> void:
	var crate: RigidBody3D = RigidBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	crate.add_child(shape)
	crate.mass = 2.0
	crate.gravity_scale = 0.0
	crate.set_meta(SurfaceMaterial.META_KEY, WOOD)
	add_child_autofree(crate)
	await wait_physics_frames(2)
	var speed: float = 800.0
	_effects.show_impact(_hit(crate, Vector3.ZERO, Vector3.BACK), Vector3.FORWARD * speed, RIFLE)
	await wait_physics_frames(2)
	var expected: float = RIFLE.round_momentum(speed) * WOOD.impulse_share / crate.mass
	assert_almost_eq(crate.linear_velocity.z, -expected, 0.01)
	assert_almost_eq(RIFLE.round_momentum(speed), 3.2, 0.0001, "4 g at 800 m/s")


func test_a_basis_facing_any_normal_is_a_proper_rotation() -> void:
	for normal: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT]:
		var basis: Basis = ImpactEffects.basis_facing(normal)
		assert_almost_eq(basis.y, normal, Vector3.ONE * 0.0001)
		assert_almost_eq(basis.determinant(), 1.0, 0.0001)
