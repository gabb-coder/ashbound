extends RemotePlayerCase
## Another peer's downed body as it is drawn: dragging itself along, its legs
## trail without stepping, and it is propped on one arm while the other
## hand keeps hold of the weapon.

const DOWNED_CONDITION: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
## How fast the test drags the body along, m/s (the movement settings'
## crawl speed).
const CRAWL_VELOCITY: Vector3 = Vector3(0.0, 0.0, -0.6)
## Time for the drawn body to come up to crawling speed before it is
## watched, s.
const CRAWL_LEAD: float = 0.5
const CRAWL_WATCHED: float = 2.0
## How far a trailing foot may wander while the body drags itself, m.
const FOOT_STILL: float = 0.01
## How close the trigger hand's wrist stays to the weapon's grip, m.
const ON_THE_GRIP: float = 0.03

var _figure: PlayerFigure


func before_each() -> void:
	super()
	_figure = _player.get_node("Body")
	# The test poses the body itself, on its own clock.
	_figure.set_process(false)


func _go_down() -> void:
	_drive(0.5, Vector3.ZERO, STAND)
	_remote.set_condition(DOWNED_CONDITION)
	_drive(_settings.downed_seconds + 0.3, Vector3.ZERO, DOWNED)
	_figure._process(FRAME)


## Drags the body along at CRAWL_VELOCITY for `seconds`, posing it every
## frame; returns how far each foot's ankle wandered, m, after `lead` s.
func _crawl(seconds: float, lead: float) -> Array[float]:
	var flags: int = PlayerStateFlags.pack(DOWNED, true, false, false)
	var started: float = _now
	var lows: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var highs: Array[Vector3] = [-Vector3.INF, -Vector3.INF]
	while _now < started + seconds:
		while _next_send <= _now:
			var at: Vector3 = CRAWL_VELOCITY * (_next_send - started)
			_player.push_remote_state(_next_send, _next_send, at, 0.0, 0.0, flags)
			_next_send += SEND_INTERVAL
		if _remote.update(_now, FRAME):
			_listen()
			_figure._process(FRAME)
			if _now >= started + lead:
				for index: int in 2:
					var side: float = PlayerFigure.LEFT if index == 0 else PlayerFigure.RIGHT
					var foot: Vector3 = _figure.get_foot_position(side)
					lows[index] = lows[index].min(foot)
					highs[index] = highs[index].max(foot)
		_now += FRAME
	return [(highs[0] - lows[0]).length(), (highs[1] - lows[1]).length()]


func _wrist(side: String) -> Vector3:
	var forearm: Node3D = _figure.get_node("Forearm" + side)
	return forearm.global_transform * Vector3(0.0, -_figure.settings.forearm_length, 0.0)


func test_a_crawling_body_drags_its_legs_without_stepping() -> void:
	_go_down()
	_forget_watched()
	var wandered: Array[float] = _crawl(CRAWL_LEAD + CRAWL_WATCHED, CRAWL_LEAD)
	assert_gt(_remote.movement.state.velocity.length(), 0.3, "it is moving")
	assert_eq(_footwork, 0, "no footfalls")
	for index: int in 2:
		assert_lt(wandered[index], FOOT_STILL, "foot %d trails, it does not swing" % index)


func test_a_downed_body_props_on_one_arm_and_holds_the_weapon_with_the_other() -> void:
	_go_down()
	var grip: Node3D = _player._weapon.get_grip_points()[0]
	assert_lt(
		_wrist("Right").distance_to(grip.global_position), ON_THE_GRIP,
		"the trigger hand keeps hold of the weapon"
	)
	var support: Vector3 = _figure.to_local(_wrist("Left"))
	assert_almost_eq(support.y, _figure.settings.ankle_height, 0.05, "the other is planted")
	assert_lt(support.z, 0.0, "ahead of the body")
