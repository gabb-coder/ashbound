extends VitalsLinkCase
## PlayerVitalsLink on the real player scene, offline, with Combat's own
## PlayerHealth judging as the host: the revive trigger's layer, the input
## gate and lowered weapon, the respawn teleport, the revive search and the
## requests it makes, and the flinch from a hit. A teammate is a player under
## another peer's authority, standing where the test puts it.


func test_the_trigger_is_on_the_interactable_layer_only_while_downed() -> void:
	var me: Player = await spawn_local()
	var trigger: Area3D = me.get_vitals_link().get_trigger()
	var sphere: SphereShape3D = (trigger.get_child(0) as CollisionShape3D).shape
	assert_eq(trigger.get_parent(), me)
	assert_eq(sphere.radius, health.settings.revive_range)
	assert_eq(trigger.position, Vector3(0.0, 0.4, 0.0))
	assert_false(trigger.monitoring)
	assert_eq(trigger.collision_mask, 0)
	var seen: Array[int] = [trigger.collision_layer]
	var bleed_out: float = put_down(LOCAL)
	seen.append(trigger.collision_layer)
	health.advance(bleed_out)
	assert_eq(health.get_condition(LOCAL), DEAD)
	seen.append(trigger.collision_layer)
	health.advance(health.get_vitals(LOCAL).timer_ends_at)
	assert_eq(health.get_condition(LOCAL), ALIVE)
	seen.append(trigger.collision_layer)
	assert_eq(seen, [0, PhysicsLayers.INTERACTABLE, 0, 0], "up, downed, dead, respawned")


func test_going_down_gates_input_and_lowers_the_weapon_until_revived() -> void:
	var me: Player = await spawn_local()
	var link: PlayerVitalsLink = me.get_vitals_link()
	var input: PlayerInput = me.get_node("PlayerInput")
	var weapon: Weapon = me.get_node("Head/Camera3D/Weapon")
	var full: int = weapon.ammo_in_magazine
	add_teammate(TEAMMATE, me.get_world_position() + IN_REACH)
	put_down(LOCAL)
	assert_eq(input.condition, DOWNED)
	assert_false(link.allows_weapon())
	Input.action_press(&"fire")
	await ticks(1)
	assert_eq(me.get_movement_state().stance, PlayerStance.Kind.DOWNED)
	await ticks(TICKS_PER_SECOND)
	assert_eq(weapon.get_lowered_amount(), 1.0, "lowered while down")
	assert_eq(weapon.ammo_in_magazine, full, "and never fired")
	Input.action_release(&"fire")
	health._take_revive_request(TEAMMATE, LOCAL, true)
	health.advance(health.get_vitals(LOCAL).revive_ends_at)
	assert_eq(input.condition, ALIVE)
	assert_true(link.allows_weapon())
	await ticks(TICKS_PER_SECOND)
	assert_ne(me.get_movement_state().stance, PlayerStance.Kind.DOWNED, "got up")
	assert_eq(weapon.get_lowered_amount(), 0.0, "raised again")


func test_a_respawn_teleports_to_the_point_and_forgets_the_ground() -> void:
	WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0))
	health.settings.respawn_origin = Vector3(605.0, 0.0, -3.0)
	var me: Player = await spawn_local(Vector3(30.0, 0.0, 12.0))
	health.advance(put_down(LOCAL))
	assert_eq(health.get_condition(LOCAL), DEAD)
	assert_eq(me.get_vitals_link().get_condition(), DEAD)
	await ticks(TICKS_PER_SECOND)
	assert_eq(me.get_movement_state().stance, PlayerStance.Kind.DOWNED, "a dead body stays down")
	var eye: float = me.get_eye_position().y - me.global_position.y
	assert_almost_eq(eye, me.movement_settings.downed_eye_height, 0.001, "at downed eye height")
	health.advance(health.get_vitals(LOCAL).timer_ends_at)
	assert_eq(me.global_position, Vector3(5.0, 0.0, -3.0), "the canonical point, here")
	assert_eq(me.velocity, Vector3.ZERO)
	assert_false(me.is_grounded(), "the old ground is forgotten")
	await ticks(SETTLE_TICKS)
	assert_true(me.is_grounded(), "and the new ground found")
	assert_almost_eq(me.get_world_position(), Vector3(605.0, 0.0, -3.0), Vector3.ONE * 0.01)
	assert_eq(health.get_health(LOCAL), 100.0)
	assert_true(health.is_protected(LOCAL))


func test_a_teammate_seen_down_late_is_put_down_on_spawn() -> void:
	var me: Player = await spawn_local()
	add_teammate(TEAMMATE, me.get_world_position() + IN_REACH)
	put_down(TEAMMATE)
	var mate: Player = spawn(TEAMMATE, me.global_position + IN_REACH)
	assert_false(mate.is_local())
	assert_eq(mate.get_vitals_link().get_condition(), DOWNED, "read in its own _ready")
	assert_eq(mate._remote.get_condition(), DOWNED)
	assert_eq(mate.get_vitals_link().get_trigger().collision_layer, PhysicsLayers.INTERACTABLE)
	health.advance(health.get_vitals(TEAMMATE).timer_ends_at)
	assert_eq(mate._remote.get_condition(), DEAD)
	assert_eq(mate.get_vitals_link().get_trigger().collision_layer, 0)
	assert_eq(me.get_vitals_link().get_condition(), ALIVE, "only its own player changes")


func test_the_search_finds_a_downed_teammate_in_reach_and_not_beyond() -> void:
	var me: Player = await spawn_local()
	var mate: Player = spawn(TEAMMATE, me.global_position + IN_REACH)
	add_teammate(TEAMMATE, me.get_world_position() + IN_REACH)
	await ticks(SEARCH_TICKS)
	assert_eq(me.get_vitals_link().get_reach_target(), 0, "nobody down")
	put_down(TEAMMATE)
	await ticks(SEARCH_TICKS)
	assert_eq(me.get_vitals_link().get_reach_target(), TEAMMATE)
	mate.global_position = me.global_position + OUT_OF_REACH
	await ticks(SEARCH_TICKS)
	assert_eq(me.get_vitals_link().get_reach_target(), 0, "beyond the trigger")
	assert_eq(announced, [TEAMMATE, 0])
	assert_eq(mate.get_vitals_link().get_reach_target(), 0, "only the local player searches")


func test_holding_interact_asks_once_and_letting_go_stops_it() -> void:
	var me: Player = await spawn_local()
	downed_teammate_near(me, IN_REACH)
	raised.clear()
	Input.action_press(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, LOCAL)
	assert_false(me.get_vitals_link().allows_weapon(), "reviving lowers the weapon")
	health._end_revive(TEAMMATE)
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, 0, "asked once, not every tick")
	Input.action_release(&"interact")
	await ticks(SEARCH_TICKS)
	Input.action_press(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, LOCAL, "a fresh press asks again")
	Input.action_release(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, 0, "letting go stops it")
	assert_true(me.get_vitals_link().allows_weapon())
	assert_eq(revive_entries().size(), 4, "start, cancel, start, cancel")


func test_walking_out_of_reach_while_holding_lets_go() -> void:
	var me: Player = await spawn_local()
	var mate: Player = downed_teammate_near(me, IN_REACH)
	Input.action_press(&"interact")
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, LOCAL)
	mate.global_position = me.global_position + OUT_OF_REACH
	await ticks(SEARCH_TICKS)
	assert_eq(health.get_vitals(TEAMMATE).reviver_peer_id, 0, "the link let go, not the host")


func test_a_hit_kicks_the_camera_and_slows_the_body_for_flinch_seconds() -> void:
	var me: Player = await spawn_local()
	var camera: Camera3D = me.get_node("Head/Camera3D")
	var ahead: Vector3 = me.get_world_position() + Vector3(0.0, 1.5, -5.0)
	assert_true(health.damage(LOCAL, 20.0, ahead, &"test"))
	assert_almost_eq(me._locomotion.speed_scale, 0.75, 1e-6, "half the full flinch")
	var ticks: int = 0
	var peak_lift: float = 0.0
	while me._locomotion.speed_scale < 1.0 and ticks < TICKS_PER_SECOND:
		await get_tree().physics_frame
		ticks += 1
		peak_lift = maxf(peak_lift, camera.position.y)
	var expected: int = roundi(health.settings.flinch_seconds * TICKS_PER_SECOND)
	assert_almost_eq(ticks, expected, 1, "for flinch_seconds, then restored")
	assert_eq(me._locomotion.speed_scale, 1.0)
	assert_gt(peak_lift, 0.0, "a blow from ahead lifts the view")
	assert_true(health.damage(LOCAL, 60.0, ahead, &"test"))
	assert_almost_eq(me._locomotion.speed_scale, 0.5, 1e-6, "full from hurt_full_damage up")
