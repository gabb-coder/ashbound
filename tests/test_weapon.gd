extends GutTest

const WEAPON_SCENE: PackedScene = preload("res://src/weapons/weapon.tscn")
const DELTA: float = 1.0 / 60.0
const ORIGIN: Vector3 = Vector3(0.0, 1.0, 0.0)
const AIM: Vector3 = Vector3.FORWARD
const WALL_DISTANCE: float = 10.0
const WALL_THICKNESS: float = 1.0
const HITBOX_DISTANCE: float = 5.0
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
## How long a round takes to cross the test range, in physics frames.
const FLIGHT_FRAMES: int = 6

var _data: WeaponData
var _weapon: Weapon


func before_each() -> void:
	_data = WeaponFixtures.steady(1.0)
	_data.rounds_per_minute = 600.0
	_data.magazine_size = 3
	_data.reserve_ammo = 4
	_data.reload_seconds = 0.5
	_data.max_range = 50.0
	_data.tracer_every = 1
	_weapon = WEAPON_SCENE.instantiate()
	_weapon.data = _data
	add_child_autofree(_weapon)
	# Time is advanced by hand so the tests do not depend on frame timing.
	_weapon.set_physics_process(false)


func after_each() -> void:
	_clear_effects()


func _tracers() -> Array[Tracer]:
	var tracers: Array[Tracer] = []
	for child: Node in get_tree().root.get_children():
		if child is Tracer and not child.is_queued_for_deletion():
			tracers.append(child)
	return tracers


func _bursts() -> Array[ImpactBurst]:
	var bursts: Array[ImpactBurst] = []
	for child: Node in get_tree().root.get_children():
		if child is ImpactBurst and not child.is_queued_for_deletion():
			bursts.append(child)
	return bursts


func _clear_effects() -> void:
	Combat.rounds.clear()
	for tracer: Tracer in _tracers():
		tracer.free()
	for burst: ImpactBurst in _bursts():
		burst.free()


## What the round simulator announced for the latest landing: the Shot, the
## HitscanResult, the round's velocity and whether this peer fired it.
func _landing() -> Array:
	return get_signal_parameters(Combat.rounds, "round_landed")


func _advance(seconds: float) -> void:
	for _step: int in ceili(seconds / DELTA):
		_weapon._physics_process(DELTA)


func _fire() -> bool:
	return _weapon.try_fire(ORIGIN, AIM)


func _empty_magazine() -> void:
	for _shot: int in _data.magazine_size:
		_fire()
		_advance(_data.seconds_per_shot())


func _add_wall(distance: float = WALL_DISTANCE) -> CollisionObject3D:
	var wall: CollisionObject3D = _add_box(StaticBody3D.new(), PhysicsLayers.WORLD, distance)
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	return wall


func _add_box(node: CollisionObject3D, layer: int, distance: float) -> CollisionObject3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4.0, 4.0, WALL_THICKNESS)
	shape.shape = box
	node.add_child(shape)
	node.collision_layer = layer
	node.collision_mask = 0
	node.position = ORIGIN + AIM * distance
	add_child_autofree(node)
	return node


func test_starts_with_full_magazine_and_reserve() -> void:
	assert_eq(_weapon.ammo_in_magazine, 3)
	assert_eq(_weapon.ammo_in_reserve, 4)
	assert_true(_weapon.can_fire())


func test_fire_uses_one_round_and_reports_it() -> void:
	watch_signals(_weapon)
	assert_true(_fire())
	assert_eq(_weapon.ammo_in_magazine, 2)
	assert_signal_emitted_with_parameters(_weapon, "ammo_changed", [2, 4])
	assert_signal_emit_count(_weapon, "fired", 1)


func test_fire_rate_limits_shots() -> void:
	assert_true(_fire())
	assert_false(_fire(), "second shot in the same instant is refused")
	_advance(_data.seconds_per_shot() * 0.5)
	assert_false(_fire(), "still cooling down")
	_advance(_data.seconds_per_shot() * 0.5)
	assert_true(_fire())
	assert_eq(_weapon.ammo_in_magazine, 1)


func test_sustained_fire_averages_the_true_rate() -> void:
	# 700 rounds per minute is 5.14 physics frames per shot, not a whole number.
	_data.rounds_per_minute = 700.0
	_data.magazine_size = 100
	_weapon.ammo_in_magazine = 100
	var seconds: float = 3.0
	for _step: int in roundi(seconds / DELTA):
		_fire()
		_weapon._physics_process(DELTA)
	var fired: int = 100 - _weapon.ammo_in_magazine
	assert_between(fired, 35, 36, "700 rpm for 3 seconds is 35 shots")


func test_unused_readiness_does_not_bank_extra_shots() -> void:
	_fire()
	_advance(1.0)
	assert_true(_fire())
	assert_false(_fire(), "waiting longer than the cooldown earns no bonus shot")


func test_empty_magazine_reloads_instead_of_firing() -> void:
	_empty_magazine()
	watch_signals(_weapon)
	assert_false(_fire())
	assert_true(_weapon.is_reloading())
	assert_signal_emitted_with_parameters(_weapon, "reload_changed", [true])
	assert_signal_not_emitted(_weapon, "fired")


func test_reload_refills_from_reserve_after_delay() -> void:
	_fire()
	assert_true(_weapon.start_reload())
	_advance(_data.reload_seconds * 0.5)
	assert_true(_weapon.is_reloading())
	assert_eq(_weapon.ammo_in_magazine, 2, "nothing moves until the reload completes")
	watch_signals(_weapon)
	_advance(_data.reload_seconds * 0.5)
	assert_false(_weapon.is_reloading())
	assert_eq(_weapon.ammo_in_magazine, 3)
	assert_eq(_weapon.ammo_in_reserve, 3)
	assert_signal_emitted_with_parameters(_weapon, "reload_changed", [false])


func test_cannot_fire_while_reloading() -> void:
	_fire()
	_advance(_data.seconds_per_shot())
	_weapon.start_reload()
	assert_false(_fire())
	assert_eq(_weapon.ammo_in_magazine, 2)


func test_reload_takes_only_what_the_reserve_has() -> void:
	_empty_magazine()
	_weapon.start_reload()
	_advance(_data.reload_seconds)
	assert_eq([_weapon.ammo_in_magazine, _weapon.ammo_in_reserve], [3, 1])
	_empty_magazine()
	_weapon.start_reload()
	_advance(_data.reload_seconds)
	assert_eq([_weapon.ammo_in_magazine, _weapon.ammo_in_reserve], [1, 0])


func test_reload_refused_when_full_or_out_of_reserve() -> void:
	assert_false(_weapon.start_reload(), "magazine is full")
	_weapon.ammo_in_reserve = 0
	_fire()
	assert_false(_weapon.start_reload(), "no reserve ammo")
	assert_false(_weapon.is_reloading())


func test_firing_sends_off_a_round_described_in_world_terms() -> void:
	WorldOrigin.offset = Vector3i(2048, 0, 0)
	watch_signals(_weapon)
	var before: float = NetManager.session_time()
	_fire()
	var shot: Shot = get_signal_parameters(_weapon, "fired")[0]
	assert_almost_eq(shot.origin, WorldOrigin.to_world(ORIGIN), Vector3.ONE * 0.001)
	assert_almost_eq(shot.direction, AIM, Vector3.ONE * 0.0001)
	assert_between(shot.fire_time, before, NetManager.session_time())
	assert_eq(shot.weapon, _data)
	assert_eq(shot.shooter_peer_id, _weapon.get_multiplayer_authority())
	assert_eq(Combat.rounds.get_round_count(), 1, "and it is in flight")
	WorldOrigin.reset()


func test_barrel_is_raised_for_the_weapons_zero_range() -> void:
	_data.zero_range = 100.0
	_data.max_range = 200.0
	watch_signals(_weapon)
	_fire()
	var shot: Shot = get_signal_parameters(_weapon, "fired")[0]
	assert_gt(shot.direction.y, 0.0)
	assert_almost_eq(shot.direction.angle_to(AIM), Ballistics.zero_angle(_data), 0.00001)


func test_a_close_round_strikes_world_geometry_at_once() -> void:
	var wall: CollisionObject3D = _add_wall()
	await wait_physics_frames(2)
	watch_signals(Combat.rounds)
	_fire()
	assert_signal_emitted(Combat.rounds, "round_landed")
	var hit: HitscanResult = _landing()[1]
	assert_eq(hit.collider, wall)
	var expected: Vector3 = ORIGIN + AIM * (WALL_DISTANCE - WALL_THICKNESS / 2.0)
	assert_almost_eq(hit.end_position, expected, Vector3.ONE * 0.01)
	assert_almost_eq(hit.normal, -AIM, Vector3.ONE * 0.01)
	assert_true(_landing()[3], "it is this peer's own round")
	assert_eq(Combat.rounds.get_round_count(), 0)


func test_a_distant_round_strikes_only_once_it_has_flown_there() -> void:
	var first_step: float = _data.muzzle_velocity / 60.0
	var wall: CollisionObject3D = _add_wall(first_step * 2.5)
	await wait_physics_frames(2)
	watch_signals(Combat.rounds)
	_fire()
	assert_signal_not_emitted(Combat.rounds, "round_landed", "not on the frame of the shot")
	assert_eq(Combat.rounds.get_round_count(), 1)
	await wait_physics_frames(FLIGHT_FRAMES)
	assert_signal_emitted(Combat.rounds, "round_landed")
	assert_eq(_landing()[1].collider, wall)


func test_round_strikes_a_hitbox_area_in_front_of_a_wall() -> void:
	_add_wall()
	var hitbox: CollisionObject3D = _add_box(Area3D.new(), PhysicsLayers.HITBOX, HITBOX_DISTANCE)
	hitbox.set_meta(SurfaceMaterial.META_KEY, STONE)
	await wait_physics_frames(2)
	watch_signals(Combat.rounds)
	_fire()
	assert_eq(_landing()[1].collider, hitbox)


func test_round_passes_through_bodies_on_other_layers() -> void:
	var wall: CollisionObject3D = _add_wall()
	for layer: int in [
		PhysicsLayers.PLAYER_BODY, PhysicsLayers.ENEMY_BODY,
		PhysicsLayers.INTERACTABLE, PhysicsLayers.PROJECTILE,
	]:
		_add_box(StaticBody3D.new(), layer, HITBOX_DISTANCE)
	await wait_physics_frames(2)
	watch_signals(Combat.rounds)
	_fire()
	assert_eq(_landing()[1].collider, wall)


func test_excluded_collider_is_ignored() -> void:
	var wall: CollisionObject3D = _add_wall()
	await wait_physics_frames(2)
	watch_signals(Combat.rounds)
	_weapon.try_fire(ORIGIN, AIM, [wall.get_rid()])
	await wait_physics_frames(FLIGHT_FRAMES)
	assert_signal_not_emitted(Combat.rounds, "round_landed")


func test_a_miss_is_spent_at_the_weapons_range_without_landing() -> void:
	watch_signals(Combat.rounds)
	_fire()
	assert_eq(Combat.rounds.get_round_count(), 1)
	await wait_physics_frames(FLIGHT_FRAMES)
	assert_eq(Combat.rounds.get_round_count(), 0)
	assert_signal_not_emitted(Combat.rounds, "round_landed")


func test_a_strike_throws_the_struck_surfaces_debris_and_leaves_its_mark() -> void:
	var wall: CollisionObject3D = _add_wall()
	await wait_physics_frames(2)
	watch_signals(EventBus)
	var marks: int = Combat.impacts.get_decal_count()
	_fire()
	assert_eq(_bursts().size(), 1)
	var burst: ImpactBurst = _bursts()[0]
	assert_eq(burst.scene_file_path, STONE.impact_scene.resource_path)
	assert_almost_eq(burst.global_position.z, -(WALL_DISTANCE - WALL_THICKNESS / 2.0), 0.01)
	assert_almost_eq(burst.global_basis.y, -AIM, Vector3.ONE * 0.001, "thrown out from the face")
	assert_eq(Combat.impacts.get_decal_count(), marks + 1)
	assert_true(wall.get_children().any(func(child: Node) -> bool: return child is Decal or child is ImpactMark))
	assert_signal_emitted(EventBus, "surface_struck")
	assert_eq(get_signal_parameters(EventBus, "surface_struck")[1], STONE.id)
	await wait_seconds(burst.lifetime_seconds + 0.3)
	assert_false(is_instance_valid(burst), "the burst removes itself")


func test_a_surface_with_no_material_shows_nothing_rather_than_a_stand_in() -> void:
	var wall: CollisionObject3D = _add_wall()
	wall.remove_meta(SurfaceMaterial.META_KEY)
	await wait_physics_frames(2)
	watch_signals(EventBus)
	_fire()
	assert_eq(_bursts().size(), 0)
	assert_signal_not_emitted(EventBus, "surface_struck")
	assert_null(SurfaceMaterial.of(wall))


func test_firing_kicks_the_weapon_model_and_it_settles() -> void:
	var viewmodel: WeaponViewmodel = _weapon.get_node("Viewmodel")
	var rest: Vector3 = viewmodel.position
	_fire()
	assert_almost_eq(viewmodel.get_kick(), 1.0, 0.0001)
	await wait_process_frames(2)
	assert_gt(viewmodel.position.z, rest.z, "pushed back toward the wielder")
	await wait_seconds(0.6)
	assert_almost_eq(viewmodel.position, rest, Vector3.ONE * 0.001)


func test_reloading_lowers_the_weapon_model_until_it_finishes() -> void:
	var viewmodel: WeaponViewmodel = _weapon.get_node("Viewmodel")
	var rest: Vector3 = viewmodel.position
	_fire()
	_weapon.start_reload()
	await wait_seconds(0.4)
	assert_lt(viewmodel.position.y, rest.y - 0.05)
	_advance(_data.reload_seconds + DELTA)
	await wait_seconds(0.8)
	assert_almost_eq(viewmodel.position, rest, Vector3.ONE * 0.001)


func test_firing_flashes_the_muzzle_briefly() -> void:
	assert_false(_weapon.is_showing_muzzle_flash())
	_fire()
	assert_true(_weapon.is_showing_muzzle_flash())
	await wait_seconds(_weapon.muzzle_flash_seconds + 0.2)
	assert_false(_weapon.is_showing_muzzle_flash())


func test_a_tracer_round_leaves_from_the_muzzle_and_follows_the_round() -> void:
	_fire()
	assert_eq(_tracers().size(), 1)
	var tracer: Tracer = _tracers()[0]
	await wait_physics_frames(2)
	await wait_process_frames(2)
	var along: float = (tracer.get_head() - ORIGIN).dot(AIM)
	assert_gt(along, _data.muzzle_velocity / 60.0, "it has flown at least a step")
	assert_lt((tracer.get_head() - (ORIGIN + AIM * along)).length(), 0.05, "on the round's path")


func test_only_every_few_rounds_is_a_tracer() -> void:
	_data.tracer_every = 3
	_data.magazine_size = 6
	_weapon.ammo_in_magazine = 6
	var tracers: int = 0
	for _shot: int in 6:
		_fire()
		tracers += _tracers().size()
		_clear_effects()
		_advance(_data.seconds_per_shot())
	assert_eq(tracers, 2)


func test_a_weapon_with_no_tracer_rounds_draws_none() -> void:
	_data.tracer_every = 0
	_fire()
	assert_eq(_tracers().size(), 0)
	assert_eq(Combat.rounds.get_round_count(), 1, "the round still flies")


func test_showing_a_reported_shot_flies_it_without_firing() -> void:
	_add_wall()
	await wait_physics_frames(2)
	watch_signals(_weapon)
	watch_signals(Combat.rounds)
	var shot: Shot = Shot.create(ORIGIN, AIM, NetManager.session_time(), _data, 5)
	_weapon.show_remote_shot(shot)
	assert_true(_weapon.is_showing_muzzle_flash())
	assert_eq(_tracers().size(), 1)
	assert_eq(_bursts().size(), 1)
	assert_false(_landing()[3], "another peer's round: this peer makes no claim for it")
	assert_eq(_weapon.ammo_in_magazine, _data.magazine_size, "no round is used")
	assert_signal_not_emitted(_weapon, "fired")


func test_firing_opens_the_weapons_spread_and_it_closes_again() -> void:
	_data.spread.hip_degrees = 1.0
	_data.spread.per_shot_degrees = 0.5
	_data.spread.recovery_degrees_per_second = 5.0
	assert_almost_eq(_weapon.get_spread_degrees(), 1.0, 0.0001)
	_fire()
	assert_almost_eq(_weapon.get_spread_degrees(), 1.5, 0.0001)
	_advance(0.2)
	assert_almost_eq(_weapon.get_spread_degrees(), 1.0, 0.0001)


func test_spread_follows_what_the_wielders_body_is_doing() -> void:
	_data.spread.hip_degrees = 1.0
	_data.spread.aimed_degrees = 0.1
	_data.spread.airborne_degrees = 2.0
	var state: MovementState = MovementState.new()
	_weapon.follow(state)
	state.aim_amount = 1.0
	assert_almost_eq(_weapon.get_spread_degrees(), 0.1, 0.0001)
	state.on_floor = false
	assert_almost_eq(_weapon.get_spread_degrees(), 2.1, 0.0001)


func test_spread_stays_within_the_cone() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var spread_degrees: float = 2.0
	var widest: float = 0.0
	for _sample: int in 200:
		var direction: Vector3 = Hitscan.apply_spread(AIM, spread_degrees, rng)
		assert_almost_eq(direction.length(), 1.0, 0.0001)
		widest = maxf(widest, rad_to_deg(direction.angle_to(AIM)))
	assert_lte(widest, spread_degrees + 0.001)
	assert_gt(widest, spread_degrees * 0.5, "shots actually scatter")


func test_spread_works_when_aiming_straight_up() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var direction: Vector3 = Hitscan.apply_spread(Vector3.UP, 2.0, rng)
	assert_almost_eq(direction.length(), 1.0, 0.0001)
	assert_lte(rad_to_deg(direction.angle_to(Vector3.UP)), 2.001)
