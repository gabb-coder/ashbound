extends DragTryCase
## The drag try-out as its jaws close: however you stand or fly just then,
## nothing jumps and you end up on the ground.


func _eyes() -> float:
	return (drag_try.player.get_node(^"Head") as Node3D).global_position.y


## How far the eyes go at most from one tick to the next, m, for `seconds`
## from its spring.
func _biggest_eye_step(seconds: float) -> float:
	var before: float = _eyes()
	var biggest: float = 0.0
	var tick: int = Engine.get_physics_frames()
	var last: int = tick + roundi(seconds * Engine.physics_ticks_per_second)
	while tick < last:
		await get_tree().process_frame
		var ticks: int = Engine.get_physics_frames() - tick
		if ticks > 0:
			biggest = maxf(biggest, absf(_eyes() - before) / ticks)
			before = _eyes()
			tick += ticks
	return biggest


func test_gripped_in_mid_jump_you_come_down_to_the_ground() -> void:
	open(hurried())
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.HAULING, 8.0)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	await be_gripped()
	assert_gt(drag_try.rider.body.shoulders.y, HAUL.standing_height + 0.1, "caught in the air")
	assert_almost_eq(drag_try.rider.body.feet.y, 0.0, 0.03)
	assert_lt(await _biggest_eye_step(1.2), 0.12, "and it is a fall, not a jump cut")
	assert_eq(drag_try.rider.mode, HauledPlayer.Mode.HELD)
	assert_almost_eq(drag_try.player.global_position.y, 0.0, 0.03)
	assert_lt(_eyes(), 0.8)


func test_gripped_crouching_you_do_not_pop_up() -> void:
	open(hurried())
	Input.action_press(&"crouch")
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.HAULING, 8.0)
	var crouched: float = _eyes()
	assert_lt(crouched, 1.2)
	await be_gripped()
	assert_lt(await _biggest_eye_step(1.0), 0.1)
	await wait_until(func() -> bool: return drag_try.rider.mode == HauledPlayer.Mode.HELD, 2.0)
	drag_try.rider.rise()
	assert_lt(await _biggest_eye_step(HAUL.rise_seconds + 0.3), 0.1, "nor as you get up")
	assert_true(drag_try.rider.is_free())
	assert_almost_eq(_eyes(), crouched, 0.05, "crouching still")


func test_with_your_back_to_it_the_view_is_not_whipped_round() -> void:
	open(hurried())
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.BREATHING, 8.0)
	var at_it: Vector3 = drag_try.monster.global_position - drag_try.player.global_position
	var away: float = atan2(at_it.x, at_it.z)
	drag_try.player.apply_look(Vector2(angle_difference(away, drag_try.player.get_yaw()), 0.0))
	await be_gripped()
	var from: float = drag_try.player.get_yaw()
	var before: float = from
	var fastest: float = 0.0
	for _frame: int in 120:
		var began: int = Time.get_ticks_usec()
		await get_tree().process_frame
		var passed: float = maxf(get_process_delta_time(), (Time.get_ticks_usec() - began) * 1e-6)
		var now: float = drag_try.player.get_yaw()
		fastest = maxf(fastest, rad_to_deg(absf(angle_difference(before, now))) / passed)
		before = now
	assert_lt(fastest, HAUL.view_turn_speed * 1.1)
	await wait_seconds(1.0)
	assert_gt(
		absf(rad_to_deg(angle_difference(from, drag_try.player.get_yaw()))), 120.0, "but it comes"
	)


func test_at_the_lamp_it_gets_off_you_without_treading_on_your_legs() -> void:
	open(hurried())
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await be_gripped()
	await wait_for(Hauler.Phase.SEATED, 25.0)
	await wait_seconds(0.6)
	var figure: MonsterFigure = drag_try.monster.get_node(^"Figure") as MonsterFigure
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", false, false)[0]
	var nearest: float = INF
	while drag_try.hauler.seated_for() < 1.0 and drag_try.hauler.phase_seconds < 8.0:
		await get_tree().process_frame
		var body: DraggedBody = drag_try.rider.body
		for leg: int in [MonsterGait.Leg.HIND_LEFT, MonsterGait.Leg.HIND_RIGHT]:
			var bone: int = MonsterBones.leg_bone(leg, MonsterBones.Part.PAW)
			var paw: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			paw.y = 0.0
			var hips: Vector3 = body.hips(0.0)
			hips.y = 0.0
			var on_leg: Vector3 = Geometry3D.get_closest_point_to_segment(paw, hips, body.feet)
			nearest = minf(nearest, paw.distance_to(on_leg))
	assert_gt(nearest, 0.33, "clear of both your boots")
	assert_true((figure.expression as HaulExpression).is_gentle(), "and sits, lips closed")
	assert_eq(figure.expression.jaw, 0.0, "over no open mouth")
	assert_true(figure.expression.jaw_is_exact)
	var face: HaulerFace = skeleton.get_node(^"HaulerFace")
	assert_eq(face.get_closed(), 1.0)
