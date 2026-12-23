extends HandsCase
## Carrying a lid: what it does to the carrier's movement and weapon, how it
## is drawn, and how it ends. On the real player scene.

const LID: StringName = &"lid.a"
const TICK: float = 1.0 / 60.0
## Long enough to be at full speed, ticks.
const RUN_UP: int = 60
## Long enough for the lid to be up and the rifle away, ticks.
const BLEND: int = 40

var me: Player


func before_each() -> void:
	super()
	me = await spawn_local()


func _speed() -> float:
	return Vector2(me.velocity.x, me.velocity.z).length()


func _look_of(player: Player) -> CarryLook:
	return player.get_hands_link().get_node(^"CarryLook")


func _weapon_of(player: Player) -> Weapon:
	return player._weapon


func test_a_carrier_walks_at_a_carriers_speed_and_does_not_sprint() -> void:
	var settings: PlayerMovementSettings = me.movement_settings
	press(&"move_forward")
	press(&"sprint")
	await ticks(RUN_UP)
	assert_almost_eq(_speed(), settings.sprint_speed, 0.1)
	give(LOCAL)
	await ticks(2)
	assert_gt(_speed(), settings.carry_speed + 1.0, "Slows down, does not stop dead")
	await ticks(RUN_UP)
	assert_almost_eq(_speed(), settings.carry_speed, 0.05)
	assert_eq(me.get_movement_state().stance, PlayerStance.Kind.STAND)
	Story.set_carry(LID, 0, Vector3.ZERO, 0.0)
	await ticks(RUN_UP)
	assert_almost_eq(_speed(), settings.sprint_speed, 0.1)


func test_a_carrier_crouches_no_faster_than_ever() -> void:
	give(LOCAL)
	press(&"move_forward")
	press(&"crouch")
	await ticks(RUN_UP)
	assert_almost_eq(_speed(), me.movement_settings.crouch_speed, 0.05)


func test_a_carrier_does_not_jump_or_vault() -> void:
	var block: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4.0, 1.0, 1.0)
	block.add_child(shape)
	block.position = Vector3(0.0, 0.5, -1.2)
	add_child_autofree(block)
	give(LOCAL)
	press(&"move_forward")
	await ticks(10)
	press(&"jump")
	var highest: float = 0.0
	for _tick: int in RUN_UP:
		await ticks(1)
		highest = maxf(highest, me.global_position.y)
	assert_almost_eq(highest, 0.0, 0.05)
	release(&"jump")
	Story.set_carry(LID, 0, Vector3.ZERO, 0.0)
	await ticks(5)
	press(&"jump")
	for _tick: int in RUN_UP:
		await ticks(1)
		highest = maxf(highest, me.global_position.y)
	assert_gt(highest, 0.8, "Over it once the hands are free")


func test_the_rifle_is_lowered_and_neither_fires_aims_nor_reloads() -> void:
	var weapon: Weapon = _weapon_of(me)
	press(&"aim")
	press(&"fire")
	await ticks(20)
	release(&"fire")
	var left: int = weapon.ammo_in_magazine
	assert_lt(left, weapon.data.magazine_size)
	give(LOCAL)
	await ticks(BLEND)
	assert_almost_eq(weapon.get_lowered_amount(), 1.0, 0.01)
	assert_almost_eq(weapon.get_aim_amount(), 0.0, 0.01)
	press(&"fire")
	press(&"reload")
	await ticks(BLEND)
	assert_eq(weapon.ammo_in_magazine, left)
	assert_false(weapon.is_reloading())
	Story.set_carry(LID, 0, Vector3.ZERO, 0.0)
	await ticks(BLEND * 2)
	assert_lt(weapon.ammo_in_magazine, left, "Fires again once the hands are free")


func test_an_empty_rifle_is_not_loaded_with_full_hands() -> void:
	var weapon: Weapon = _weapon_of(me)
	weapon.ammo_in_magazine = 0
	give(LOCAL)
	press(&"fire")
	await ticks(BLEND)
	assert_false(weapon.is_reloading())


func test_taking_a_lid_breaks_off_a_reload() -> void:
	var weapon: Weapon = _weapon_of(me)
	weapon.ammo_in_magazine = 3
	press(&"reload")
	await ticks(3)
	assert_true(weapon.is_reloading())
	give(LOCAL)
	await ticks(2)
	assert_false(weapon.is_reloading())
	await ticks(roundi(weapon.data.reload_seconds / TICK) + 5)
	assert_eq(weapon.ammo_in_magazine, 3)


func test_the_lid_shows_in_ones_own_view_and_goes() -> void:
	var weapon: Weapon = _weapon_of(me)
	var rest: Transform3D = weapon.transform
	give(LOCAL)
	await ticks(BLEND)
	var look: CarryLook = _look_of(me)
	assert_true(look.is_showing_lid())
	assert_eq(look.get_lid().get_parent(), weapon.get_parent(), "Goes with the camera")
	var hands: Node = look.get_lid().find_child("Hands", true, false)
	assert_gt(hands.find_children("*", "MeshInstance3D", true, false).size(), 20, "held in two hands")
	assert_lt(weapon.position.y, rest.origin.y - 0.3)
	Story.set_carry(LID, 0, Vector3.ZERO, 0.0)
	await ticks(BLEND)
	assert_false(look.is_showing_lid())
	assert_true(weapon.transform.is_equal_approx(rest))


func test_the_lid_is_in_another_players_hands() -> void:
	add_teammate(TEAMMATE, Vector3(3.0, 0.0, 0.0))
	var mate: Player = spawn(TEAMMATE, Vector3(3.0, 0.0, 0.0))
	var weapon: Weapon = _weapon_of(mate)
	await ticks(5)
	give(TEAMMATE)
	await ticks(BLEND)
	var look: CarryLook = _look_of(mate)
	assert_true(look.is_showing_lid())
	assert_false(_look_of(me).is_showing_lid())
	var lid: Node3D = look.get_lid()
	assert_between(lid.global_position.distance_to(mate.global_position), 0.5, 1.4)
	assert_lt(mate.to_local(lid.global_position).z, -0.25, "In front")
	assert_gt(mate.to_local(weapon.global_position).z, 0.1, "The rifle on the back")
	assert_false(mate.get_hands_link().allows_weapon())
	mate.free()
	GameState.remove_player(TEAMMATE)
	assert_eq(Story.carried_by(TEAMMATE), &"")


func test_who_comes_later_sees_the_lid_at_once() -> void:
	give(TEAMMATE)
	add_teammate(TEAMMATE, Vector3(3.0, 0.0, 0.0))
	var mate: Player = spawn(TEAMMATE, Vector3(3.0, 0.0, 0.0))
	await ticks(2)
	assert_true(_look_of(mate).is_showing_lid())


func test_falling_drops_the_lid_where_one_stood() -> void:
	give(LOCAL)
	await ticks(BLEND)
	put_down(LOCAL)
	await ticks(2)
	var carry: StoryCarry = Story.get_carry(LID)
	assert_eq(carry.peer_id, 0)
	assert_almost_eq(carry.world_position, me.get_world_position(), Vector3.ONE * 0.05)
	assert_false(_look_of(me).is_showing_lid())


func test_leaving_the_story_leaves_nothing_in_the_hands() -> void:
	give(LOCAL)
	await ticks(BLEND)
	end_story()
	assert_true(me.get_hands_link().allows_weapon())
	assert_false(_look_of(me).is_showing_lid())
	assert_false(me._locomotion.is_carrying)


func test_a_lid_goes_from_the_sledge_to_a_vent() -> void:
	press()
	await ticks(BLEND)
	release()
	assert_eq(Story.carried_by(LOCAL), LID)
	me.place(HoldYard.VENT_AT + Vector3(0.0, 0.0, 1.2))
	await ticks(SETTLE_TICKS)
	press()
	await ticks(BLEND)
	release()
	assert_eq(Story.state.flag(HoldYard.VENT), StoryState.LID_SET)
	assert_eq(Story.carried_by(LOCAL), &"")
	await ticks(SETTLE_TICKS)
	press()
	await ticks(roundi(HoldYard.PACK_SECONDS / TICK) + 10)
	assert_eq(Story.state.flag(HoldYard.VENT), StoryState.LID_LIDDED)
