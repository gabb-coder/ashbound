extends RemotePlayerCase
## Another peer's player on the real player scene, driven on a clock the
## test controls: the host's condition decides whether it is drawn down, and
## a respawn jump is drawn as a cut, without a streak or a stray footfall.
## How the drawn posture follows the host's word over time is in
## test_remote_condition.gd.


## The capsule's radius in player.tscn, m.
const STANDING_RADIUS: float = 0.4


func test_conditions_start_alive() -> void:
	assert_eq(_remote.get_condition(), PlayerCondition.Kind.ALIVE)


func test_a_respawn_jump_is_a_cut_with_no_streak_and_no_footfall() -> void:
	_drive(0.5, Vector3.ZERO, STAND)
	# Mid-stride, a hair before a foot lands: any stride the jump added
	# would be heard as a footfall.
	var state: MovementState = _remote.movement.state
	state.stride_phase = MovementState.PHASE_PER_STEP - 0.05
	state.previous_stride_phase = state.stride_phase
	_drive(0.6, RESPAWN_JUMP, STAND)
	assert_almost_eq(_player.global_position, RESPAWN_JUMP, Vector3.ONE * NEAR, "it moved")
	assert_eq(_between, 0, "never drawn part way")
	assert_eq(_footwork, 0, "no footfall or landing from the jump")
	assert_eq(state.stride_phase, 0.0, "the stride starts afresh where it reappears")
	assert_eq(state.step_count, 0)


func test_a_short_move_is_still_blended() -> void:
	_drive(0.5, Vector3.ZERO, STAND)
	var step: Vector3 = Vector3(_settings.walk_speed * SEND_INTERVAL, 0.0, 0.0)
	_drive(0.3, step, STAND)
	assert_gt(_between, 0, "a move inside the snap distance is drawn smoothly")


func test_an_update_claiming_downed_is_drawn_standing_while_alive() -> void:
	_drive(1.0, Vector3.ZERO, DOWNED)
	assert_eq(_remote.movement.stance.kind, STAND, "only the host puts a player down")
	assert_almost_eq(_remote.movement.stance.get_height(), _settings.stand_height, NEAR)


func test_the_host_condition_puts_the_body_down_and_keeps_a_dead_one_down() -> void:
	_remote.set_condition(PlayerCondition.Kind.DOWNED)
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, DOWNED, true)
	var head: Node3D = _player.get_node("Head")
	var collider: CollisionShape3D = _player.get_node("CollisionShape3D")
	var capsule: CapsuleShape3D = collider.shape
	assert_eq(_remote.movement.stance.kind, DOWNED)
	assert_almost_eq(capsule.height, _settings.downed_height, NEAR)
	assert_almost_eq(head.position.y, _settings.downed_eye_height, NEAR)
	assert_true(_remote.movement.is_weapon_lowered())
	var weapon: Weapon = _player.get_node("Head/Camera3D/Weapon")
	assert_eq(weapon.get_aim_amount(), 0.0, "a downed player does not aim")

	_remote.set_condition(PlayerCondition.Kind.DEAD)
	_drive(0.5, Vector3.ZERO, DOWNED)
	assert_eq(_remote.movement.stance.kind, DOWNED, "the body stays where it fell")

	_remote.set_condition(PlayerCondition.Kind.ALIVE)
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, STAND)
	assert_eq(_remote.movement.stance.kind, STAND, "up again: the updates decide")
	assert_almost_eq(capsule.height, _settings.stand_height, NEAR)
	assert_almost_eq(capsule.radius, STANDING_RADIUS, NEAR, "as wide as before it went down")


func test_a_downed_figure_lies_propped_on_an_arm() -> void:
	var figure: PlayerFigure = _player.get_node("Body")
	var pose: FigurePoseSettings = figure.settings
	_remote.set_condition(PlayerCondition.Kind.DOWNED)
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, DOWNED)
	await wait_process_frames(2)
	var pitch: float = deg_to_rad(pose.downed_torso_pitch_degrees)
	var back: float = pose.pelvis_to_eye - pose.spine_base
	var hips: float = _settings.downed_eye_height - pose.spine_base - back * cos(pitch)
	assert_almost_eq(figure.get_pelvis_height(), hips, NEAR, "hips down near the ground")
	var spine: Node3D = figure.get_node("Pelvis/Spine")
	assert_almost_eq(spine.rotation.x, -pitch, NEAR, "back pitched forward")
	var pelvis: Node3D = figure.get_node("Pelvis")
	for side: float in [PlayerFigure.LEFT, PlayerFigure.RIGHT]:
		var foot: Vector3 = figure.get_foot_position(side)
		assert_gt(foot.z, pelvis.position.z + pose.downed_foot_trail / 2.0, "legs trail behind")
		assert_gt(foot.y, 0.0, "feet above the ground")
	# Propped on the support hand; the trigger hand keeps the weapon
	# (test_downed_figure.gd).
	var forearm: Node3D = figure.get_node("ForearmLeft")
	var wrist: Vector3 = figure.to_local(
		forearm.global_transform * Vector3(0.0, -pose.forearm_length, 0.0)
	)
	assert_almost_eq(wrist.y, pose.ankle_height, 0.05, "a hand planted on the ground")
	assert_lt(wrist.z, 0.0, "ahead of the body")
