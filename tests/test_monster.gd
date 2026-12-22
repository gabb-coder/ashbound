extends GutTest
## The monster as the host has it (offline here): its body and hitboxes as
## the scene builds them, where its hitboxes are posed and recorded, and its
## death: nothing collides, the corpse sinks and is despawned. How it moves
## is in test_monster_drive.gd; its replicas, which need a client, are in
## test_enemy_sync.gd.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
const FLESH: SurfaceMaterial = preload("res://src/world/surfaces/flesh.tres")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
## Each hitbox by MonsterPose slot: [zone, damage multiplier, surface].
const HITBOXES: Array[Array] = [
	[&"throat", 2.5, FLESH], [&"head", 1.0, STONE], [&"body", 1.0, FLESH],
	[&"body", 1.0, FLESH], [&"body", 1.0, FLESH],
]
## Where it stands, canonical, with the local origin moved off the canonical
## one (as past 512 m), and which way it faces, yaw in radians.
const STAND_AT: Vector3 = Vector3(604.0, 0.0, -598.0)
const SHIFTED_ORIGIN: Vector3i = Vector3i(600, 0, -600)
const FACING: float = 0.7
## Where a second monster stands from the first, m: bodies apart.
const APART: Vector3 = Vector3(3.0, 0.0, 0.0)
const HEAD_YAW: float = 0.4
## A max_health unlike the scene's own 180, hp.
const TOUGHER: float = 240.0
const SETTLE_FRAMES: int = 10
## Far enough into a lunge windup that the throat is swollen, ticks.
const WINDUP_FRAMES: int = 40
## A corpse that sinks soon, s.
const CORPSE_SECONDS: float = 0.3
const SINK_SECONDS: float = 0.4
## Where centres may differ: float rounding, and a tick's motion of a pose.
const EXACT: float = 0.0005
const ONE_TICK: float = 0.02
## Network ids for monsters made here, clear of EnemySync's.
const FIRST_ID: int = 1 << 41

var _world: Node3D
var _made: int = 0


func before_each() -> void:
	WorldOrigin.offset = SHIFTED_ORIGIN
	_world = Node3D.new()
	add_child_autofree(_world)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	floor_body.add_child(shape)
	_world.add_child(floor_body)
	floor_body.global_position = WorldOrigin.to_local(STAND_AT + Vector3.DOWN * 0.5)


func after_each() -> void:
	WorldOrigin.reset()


func _monster(archetype: MonsterArchetype = null, at: Vector3 = STAND_AT) -> Monster:
	var monster: Monster = MONSTER_SCENE.instantiate()
	if archetype != null:
		monster.archetype = archetype
	_made += 1
	monster.prepare(FIRST_ID + _made, &"ashmaw", -1, false, Combat.enemies)
	# Placed before it enters: a body's later moves wait for the next step.
	monster.transform = Transform3D(Basis(Vector3.UP, FACING), WorldOrigin.to_local(at))
	_world.add_child(monster)
	return monster


func _hitbox(monster: Monster, slot: int) -> Hitbox:
	return monster.hitboxes.get_hitbox(slot)


func _sphere(hitbox: Hitbox) -> SphereShape3D:
	return (hitbox.get_node(^"Shape") as CollisionShape3D).shape as SphereShape3D


func test_its_body_is_an_enemy_body_that_meets_the_world_and_other_monsters() -> void:
	var monster: Monster = _monster()
	assert_eq(monster.collision_layer, PhysicsLayers.ENEMY_BODY)
	assert_eq(monster.collision_mask, PhysicsLayers.WORLD | PhysicsLayers.ENEMY_BODY)
	assert_almost_eq(monster.floor_snap_length, 0.3, 0.0001)
	assert_almost_eq(rad_to_deg(monster.floor_max_angle), 45.0, 0.001)
	assert_true(monster.get_node(^"LegRay").shape is SeparationRayShape3D)


func test_every_area_is_a_surfaced_hitbox_on_the_hitbox_layer() -> void:
	var monster: Monster = _monster()
	var areas: Array[Node] = monster.find_children("*", "Area3D", true, false)
	assert_eq(areas.size(), MonsterPose.COUNT)
	for area: Node in areas:
		var hitbox: Hitbox = area as Hitbox
		assert_not_null(hitbox, "%s is a Hitbox" % area.name)
		assert_eq(hitbox.collision_layer, PhysicsLayers.HITBOX, "%s on HITBOX alone" % area.name)
		assert_eq(hitbox.collision_layer & PhysicsLayers.WORLD, 0, "%s not on layer 1" % area.name)
		assert_not_null(hitbox.surface, "%s has a surface" % area.name)
	for slot: int in MonsterPose.COUNT:
		var hitbox: Hitbox = _hitbox(monster, slot)
		assert_eq(String(hitbox.name), MonsterPose.NAMES[slot])
		assert_eq(hitbox.zone, HITBOXES[slot][0], "%s zone" % hitbox.name)
		assert_eq(hitbox.damage_multiplier, HITBOXES[slot][1], "%s multiplier" % hitbox.name)
		assert_eq(hitbox.surface, HITBOXES[slot][2], "%s surface" % hitbox.name)


func test_the_damageable_comes_first_and_hitboxes_take_channels_in_pose_order() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	archetype.max_health = TOUGHER
	var monster: Monster = _monster(archetype)
	var damageable: Damageable = monster.damageable
	assert_lt(damageable.get_index(), monster.hitboxes.get_index())
	assert_lt(damageable.get_index(), monster.motion.get_index())
	var channels: Array[Hitbox] = damageable.get_all_hitboxes()
	for slot: int in MonsterPose.COUNT:
		assert_eq(channels[slot], _hitbox(monster, slot), "channel %d" % slot)
	assert_eq(damageable.max_health, TOUGHER, "the archetype's, not the scene's")
	assert_eq(damageable.health, TOUGHER)
	assert_eq(damageable.display_name, "ASHMAW")
	assert_false(damageable.catch_up_on_join, "its spawn record carries its health")


func test_it_gives_off_no_light() -> void:
	var monster: Monster = _monster()
	assert_eq(monster.find_children("*", "Light3D", true, false), [])
	for node: Node in monster.find_children("*", "GeometryInstance3D", true, false):
		var override: Material = (node as GeometryInstance3D).material_override
		var material: BaseMaterial3D = override as BaseMaterial3D
		assert_true(material == null or not material.emission_enabled, "%s glows" % node.name)


func test_hitboxes_stand_where_monster_pose_has_them() -> void:
	var monster: Monster = _monster()
	monster.head_yaw = HEAD_YAW
	monster.set_state(MonsterStateId.Id.WINDUP, Vector3.ZERO, MonsterFixtures.LUNGE)
	await wait_physics_frames(WINDUP_FRAMES)
	assert_almost_eq(float(monster.motion.capture()[2]), HEAD_YAW, EXACT, "sent with each snapshot")
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var state_time: float = monster.pose_time - monster.state_started_at
	assert_almost_eq(monster.pose_time, Combat.lag_compensation.pose_stamp(), 0.000001)
	MonsterPose.apply(
		monster.archetype, MonsterStateId.Id.WINDUP, state_time, MonsterFixtures.LUNGE,
		Vector3.ZERO, HEAD_YAW, centres, radii,
	)
	var root: Transform3D = monster.global_transform
	for slot: int in MonsterPose.COUNT:
		var hitbox: Hitbox = _hitbox(monster, slot)
		var expected: Vector3 = WorldOrigin.to_world(root * centres[slot])
		var at: Vector3 = WorldOrigin.to_world(hitbox.global_position)
		assert_almost_eq(at, expected, Vector3.ONE * EXACT, "%s centre" % hitbox.name)
		assert_almost_eq(hitbox.radius, radii[slot], EXACT, "%s radius" % hitbox.name)
		assert_almost_eq(_sphere(hitbox).radius, radii[slot], EXACT, "%s sphere" % hitbox.name)
	assert_gt(radii[MonsterPose.THROAT], monster.archetype.pose.throat_radius, "swelling")


func test_the_host_records_the_pose_it_shows() -> void:
	var monster: Monster = _monster()
	monster.set_state(MonsterStateId.Id.HOWL)
	await wait_physics_frames(SETTLE_FRAMES + 10)
	var history: PositionHistory = Combat.lag_compensation.history_of(monster.get_target_id())
	assert_not_null(history)
	var recorded: PackedVector3Array = PackedVector3Array()
	var recorded_radii: PackedFloat32Array = PackedFloat32Array()
	var stamp: float = history.newest_time()
	history.sample(stamp, recorded, recorded_radii)
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var state_time: float = stamp - monster.state_started_at
	MonsterPose.apply(
		monster.archetype, MonsterStateId.Id.HOWL, state_time, 0, Vector3.ZERO, 0.0, centres, radii
	)
	for slot: int in MonsterPose.COUNT:
		var expected: Vector3 = WorldOrigin.to_world(monster.global_transform * centres[slot])
		assert_almost_eq(recorded[slot], expected, Vector3.ONE * ONE_TICK, "slot %d" % slot)
		assert_almost_eq(recorded_radii[slot], radii[slot], ONE_TICK, "slot %d radius" % slot)


func test_each_monster_swells_its_own_throat() -> void:
	var lunging: Monster = _monster()
	var standing: Monster = _monster(null, STAND_AT + APART)
	lunging.set_state(MonsterStateId.Id.WINDUP, Vector3.ZERO, MonsterFixtures.LUNGE)
	await wait_physics_frames(WINDUP_FRAMES)
	var swollen: Hitbox = _hitbox(lunging, MonsterPose.THROAT)
	var calm: Hitbox = _hitbox(standing, MonsterPose.THROAT)
	assert_ne(_sphere(swollen), _sphere(calm), "a sphere of its own")
	assert_gt(_sphere(swollen).radius, _sphere(calm).radius)
	assert_almost_eq(_sphere(calm).radius, standing.archetype.pose.throat_radius, EXACT)


func test_killed_nothing_of_it_collides_and_it_stays_dead() -> void:
	var monster: Monster = _monster()
	await wait_physics_frames(SETTLE_FRAMES)
	Combat.damage_target(monster.get_target_id(), 1000.0, &"body", NetManager.HOST_PEER_ID)
	assert_false(monster.damageable.is_alive())
	assert_eq(monster.state, MonsterStateId.Id.DEAD)
	assert_eq(monster.collision_layer, 0, "the body")
	for slot: int in MonsterPose.COUNT:
		assert_eq(_hitbox(monster, slot).collision_layer, 0, "%s" % MonsterPose.NAMES[slot])
	monster.set_state(MonsterStateId.Id.HUNT)
	assert_eq(monster.state, MonsterStateId.Id.DEAD, "a corpse stays a corpse")


func test_the_corpse_lies_then_sinks_and_is_despawned() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	archetype.corpse_seconds = CORPSE_SECONDS
	archetype.sink_seconds = SINK_SECONDS
	# Registers itself as the container; it has no level to bake.
	_world.add_child(MonsterPacks.new())
	var monster: Monster = Combat.enemies.spawn(&"ashmaw", 0, STAND_AT, FACING)
	monster.archetype = archetype
	var id: int = monster.get_target_id()
	await wait_physics_frames(SETTLE_FRAMES)
	watch_signals(EventBus)
	var fell_at: float = monster.get_world_position().y
	Combat.damage_target(id, 1000.0, &"body", NetManager.HOST_PEER_ID)
	var died_at: float = monster.state_started_at
	var heights: Dictionary[float, float] = {}
	while is_instance_valid(monster) and not monster.is_queued_for_deletion():
		heights[Combat.lag_compensation.pose_stamp() - died_at] = monster.get_world_position().y
		if heights.size() > 120:
			break
		await wait_physics_frames(1)
	for since: float in heights:
		if since < CORPSE_SECONDS - ONE_TICK:
			assert_almost_eq(heights[since], fell_at, EXACT, "lying at %.2f s" % since)
	for since: float in heights:
		var eased: float = smoothstep(0.0, SINK_SECONDS, since - CORPSE_SECONDS)
		var depth: float = fell_at - heights[since]
		assert_almost_eq(depth, archetype.sink_depth * eased, EXACT, "eased down at %.2f s" % since)
	assert_lt(heights.values().min(), fell_at - archetype.sink_depth * 0.9, "sunk")
	assert_gte(heights.values().min(), fell_at - archetype.sink_depth - EXACT, "no deeper")
	assert_true(not is_instance_valid(monster) or monster.is_queued_for_deletion(), "despawned")
	assert_null(Combat.enemies.get_monster(id))
	assert_signal_emitted_with_parameters(EventBus, "enemy_despawned", [id])
