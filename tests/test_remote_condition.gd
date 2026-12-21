extends RemotePlayerCase
## How another peer's player is drawn as the host's word on whether it is
## down meets its own updates, which this peer draws a moment in the past:
## the body falls, gets up and respawns where its updates show it doing so,
## never early at an old place; a body already down when first seen is
## drawn lying there; the host's word wins if the updates never follow; and
## what the host says it is doing (reviving, being hurt) shows on it too.

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED_CONDITION: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const DEAD: PlayerCondition.Kind = PlayerCondition.Kind.DEAD
## A respawn point nearer than the player snap distance to where it fell.
const SHORT_RESPAWN: Vector3 = Vector3(4.0, 0.0, 0.0)
## The capsule's radius in player.tscn, m.
const STANDING_RADIUS: float = 0.4
## Longer than it takes the host's word to be drawn on the owner's updates.
const WORD_LEAD: float = 0.3
const TARGET: int = 7
## How far from the eye a blow comes from, m, and how hard it lands, hp (a
## full-strength one with the default health settings).
const BLOW_DISTANCE: float = 5.0
const FULL_BLOW: float = 40.0
## Least the spine's up axis must tilt away from a full blow, as a share of
## its length (about 1.5 degrees; the most is the figure's hurt lean or roll).
const LEAST_TILT_AWAY: float = 0.026


## Puts the player down and dead the way its owner reports it, lying at
## `_jump_from`, then lets the host respawn it while the updates this peer
## has still show the corpse.
func _kill_and_respawn() -> void:
	_drive(0.5, _jump_from, STAND)
	_remote.set_condition(DOWNED_CONDITION)
	_drive(_settings.downed_seconds + 0.3, _jump_from, DOWNED)
	_remote.set_condition(DEAD)
	_drive(0.5, _jump_from, DOWNED)
	_forget_watched()
	_remote.set_condition(ALIVE)


func test_a_respawned_body_stays_down_where_it_fell_until_the_cut() -> void:
	_kill_and_respawn()
	_drive(WORD_LEAD, _jump_from, DOWNED)
	assert_false(_stood_at_start, "the corpse does not get up where it fell")
	assert_almost_eq(_highest_eye_at_start, _settings.downed_eye_height, NEAR)
	_drive(_settings.downed_seconds + 0.5, _jump_to, CROUCH)
	assert_almost_eq(_player.global_position, _jump_to, Vector3.ONE * NEAR, "it moved")
	assert_eq(_between, 0, "one cut")
	assert_false(_stood_at_start, "and it rose only where it reappeared")
	assert_eq(_remote.movement.stance.kind, CROUCH, "up again, as its updates say")


func test_a_respawn_close_to_where_it_fell_is_still_a_cut() -> void:
	_jump_to = SHORT_RESPAWN
	_kill_and_respawn()
	var state: MovementState = _remote.movement.state
	state.stride_phase = MovementState.PHASE_PER_STEP - 0.05
	state.previous_stride_phase = state.stride_phase
	_drive(0.6, _jump_to, CROUCH)
	assert_almost_eq(_player.global_position, _jump_to, Vector3.ONE * NEAR, "it moved")
	assert_eq(_between, 0, "never drawn part way")
	assert_eq(_footwork, 0, "no footfall or landing from the jump")
	assert_eq(state.step_count, 0, "the stride starts afresh where it reappears")


func test_a_revived_body_gets_up_when_its_updates_show_it_getting_up() -> void:
	_remote.set_condition(DOWNED_CONDITION)
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, DOWNED)
	_remote.set_condition(ALIVE)
	_drive(WORD_LEAD, Vector3.ZERO, DOWNED)
	assert_eq(_remote.movement.stance.kind, DOWNED, "still down until its owner gets up")
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, CROUCH)
	assert_eq(_remote.movement.stance.kind, CROUCH, "then up to a crouch, as its owner does")


func test_a_body_falls_where_its_updates_show_it_falling() -> void:
	var running: Vector3 = Vector3(_settings.walk_speed * SEND_INTERVAL, 0.0, 0.0)
	var at: Vector3 = Vector3.ZERO
	for _send: int in 10:
		at += running
		_drive(SEND_INTERVAL, at, STAND)
	_remote.set_condition(DOWNED_CONDITION)
	for _send: int in roundi(WORD_LEAD / SEND_INTERVAL):
		at += running
		_drive(SEND_INTERVAL, at, STAND)
	assert_eq(_remote.movement.state.downed_amount, 0.0, "still moving as it was drawn")
	_drive(_settings.downed_seconds + 0.3, at, DOWNED)
	assert_eq(_remote.movement.stance.kind, DOWNED)
	assert_almost_eq(_eye_height(), _settings.downed_eye_height, NEAR)
	assert_eq(_falls, 1, "and is heard meeting the ground")


func test_the_hosts_word_wins_if_the_updates_never_follow() -> void:
	var wait: float = Combat.motion.settings.player_condition_wait
	_remote.set_condition(DOWNED_CONDITION)
	_drive(wait + _settings.downed_seconds + 0.2, Vector3.ZERO, STAND)
	assert_eq(_remote.movement.stance.kind, DOWNED, "put down by the host's word")
	_remote.set_condition(ALIVE)
	_drive(wait + _settings.downed_seconds + 0.2, Vector3.ZERO, DOWNED)
	assert_eq(_remote.movement.stance.kind, STAND, "and let up by it")


func test_a_body_already_dead_when_first_seen_lies_there_at_once() -> void:
	_remote.set_condition(DEAD)
	_drive(FRAME, Vector3.ZERO, DOWNED)
	assert_almost_eq(_eye_height(), _settings.downed_eye_height, NEAR, "no fall")
	assert_eq(_remote.movement.state.downed_amount, 1.0)
	_drive(1.0, Vector3.ZERO, DOWNED)
	assert_eq(_falls, 0, "nor the sound of one")


func test_a_body_learnt_dead_after_it_was_first_drawn_lies_there_at_once() -> void:
	_drive(0.1, Vector3.ZERO, DOWNED)
	_remote.set_condition(DEAD)
	_drive(FRAME * 2.0, Vector3.ZERO, DOWNED)
	assert_almost_eq(_eye_height(), _settings.downed_eye_height, NEAR, "no fall")
	_drive(1.0, Vector3.ZERO, DOWNED)
	assert_eq(_falls, 0, "nor the sound of one")


## A joiner whose first updates (already DOWNED) are drawn before the host's
## catch-up says so: drawn up meanwhile, then put straight down.
func test_a_body_learnt_down_after_it_was_first_drawn_is_not_heard_falling() -> void:
	_drive(0.2, Vector3.ZERO, DOWNED)
	_remote.set_condition(DOWNED_CONDITION)
	_drive(1.0, Vector3.ZERO, DOWNED)
	assert_eq(_remote.movement.state.downed_amount, 1.0, "lying there")
	assert_eq(_falls, 0, "and not heard falling")


func test_getting_up_gives_the_capsule_back_its_width() -> void:
	_remote.set_condition(DOWNED_CONDITION)
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, DOWNED)
	_remote.set_condition(ALIVE)
	_drive(_settings.downed_seconds + 0.5, Vector3.ZERO, STAND)
	assert_almost_eq(_capsule().height, _settings.stand_height, NEAR)
	assert_almost_eq(_capsule().radius, STANDING_RADIUS, NEAR)


func test_a_reviver_is_drawn_with_its_weapon_lowered() -> void:
	var weapon: Weapon = _player.get_node("Head/Camera3D/Weapon")
	var now: float = NetManager.session_time()
	EventBus.revive_progress_changed.emit(TARGET, REMOTE_PEER_ID, now, now + 4.0)
	_drive(0.6, Vector3.ZERO, STAND)
	assert_almost_eq(weapon.get_lowered_amount(), 1.0, NEAR, "lowered for the revive")
	EventBus.revive_progress_changed.emit(TARGET, 0, 0.0, 0.0)
	_drive(0.6, Vector3.ZERO, STAND)
	assert_almost_eq(weapon.get_lowered_amount(), 0.0, NEAR, "raised once it ends")


func test_a_reviver_put_down_keeps_its_weapon_lowered_as_it_falls() -> void:
	var weapon: Weapon = _player.get_node("Head/Camera3D/Weapon")
	var now: float = NetManager.session_time()
	EventBus.revive_progress_changed.emit(TARGET, REMOTE_PEER_ID, now, now + 4.0)
	_drive(0.6, Vector3.ZERO, STAND)
	# The host puts the reviver down and calls its revive off; its own
	# updates show it falling a moment later.
	EventBus.player_condition_changed.emit(REMOTE_PEER_ID, DOWNED_CONDITION, now + 30.0)
	EventBus.revive_progress_changed.emit(TARGET, 0, 0.0, 0.0)
	var lowest: float = weapon.get_lowered_amount()
	for _send: int in roundi(WORD_LEAD / SEND_INTERVAL):
		_drive(SEND_INTERVAL, Vector3.ZERO, STAND)
		lowest = minf(lowest, weapon.get_lowered_amount())
	for _send: int in roundi((_settings.downed_seconds + 0.3) / SEND_INTERVAL):
		_drive(SEND_INTERVAL, Vector3.ZERO, DOWNED)
		lowest = minf(lowest, weapon.get_lowered_amount())
	assert_eq(_remote.movement.stance.kind, DOWNED, "it fell")
	assert_almost_eq(lowest, 1.0, NEAR, "and the weapon never came back up")


func test_a_hurt_body_flinches_away_from_the_blow_then_settles() -> void:
	var spine: Node3D = _player.get_node("Body/Pelvis/Spine")
	_drive(0.3, Vector3.ZERO, STAND)
	_player.get_node("Body")._process(FRAME)
	var rest: float = spine.rotation.x
	var ahead: Vector3 = Vector3(0.0, 1.5, -5.0)
	EventBus.player_hurt.emit(REMOTE_PEER_ID, 40.0, ahead, &"test")
	var furthest: float = 0.0
	for _frame: int in 20:
		_drive(FRAME, Vector3.ZERO, STAND)
		_player.get_node("Body")._process(FRAME)
		furthest = maxf(furthest, spine.rotation.x - rest)
	assert_gt(furthest, deg_to_rad(2.0), "rocked back by a blow from ahead")
	for _frame: int in 60:
		_drive(FRAME, Vector3.ZERO, STAND)
		_player.get_node("Body")._process(FRAME)
	assert_almost_eq(spine.rotation.x, rest, 0.01, "and settled again")
	EventBus.player_hurt.emit(TARGET, 40.0, ahead, &"test")
	_player.get_node("Body")._process(FRAME)
	assert_almost_eq(spine.rotation.x, rest, 0.01, "another player's hurt is not its own")


## Turns the body to `yaw`, lands a full blow from `toward_blow` (a world
## direction from the eye) and returns how far the spine's up axis tilts
## along it at the furthest, as a share of its length: negative is away.
func _tilt_toward_a_blow(yaw: float, toward_blow: Vector3) -> float:
	var spine: Node3D = _player.get_node("Body/Pelvis/Spine")
	var figure: Node3D = _player.get_node("Body")
	_drive(0.5, Vector3.ZERO, STAND, false, yaw)
	figure._process(FRAME)
	var rest: Vector3 = spine.global_basis.y
	var source: Vector3 = _player.get_eye_position() + toward_blow * BLOW_DISTANCE
	EventBus.player_hurt.emit(REMOTE_PEER_ID, FULL_BLOW, WorldOrigin.to_world(source), &"test")
	var least: float = 0.0
	for _frame: int in 20:
		_drive(FRAME, Vector3.ZERO, STAND, false, yaw)
		figure._process(FRAME)
		least = minf(least, (spine.global_basis.y - rest).dot(toward_blow))
	for _frame: int in 60:
		_drive(FRAME, Vector3.ZERO, STAND, false, yaw)
		figure._process(FRAME)
	return least


func test_a_hurt_body_rocks_away_from_a_blow_from_any_side_whichever_way_it_faces() -> void:
	var cases: Array[Array] = [
		[PI / 2.0, Vector3.FORWARD, "facing -X, hit from its right"],
		[0.0, Vector3.RIGHT, "facing -Z, hit from its right"],
		[PI / 2.0, Vector3.RIGHT, "facing -X, hit from behind"],
		[-PI / 2.0, Vector3.FORWARD, "facing +X, hit from its left"],
	]
	for case: Array in cases:
		var tilt: float = _tilt_toward_a_blow(case[0], case[1])
		assert_lt(tilt, -LEAST_TILT_AWAY, "%s: the back rocks away from the blow" % case[2])
