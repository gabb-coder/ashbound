class_name HaulerSeat
extends RefCounted
## What the fetcher does once you are by the Standing Man: it steps off you,
## turns side on, sits down beside your legs and tells the others where
## you are. Somebody answers, a long way off; then it looks round at you.

enum Beat { TURNING, SETTLED, HOWLING, HEARD, ANSWERED }

## It is there this near its place, m, and this near facing its way, radians;
## or after this long, s, wherever it has got to.
const NEAR_ENOUGH: float = 0.1
const STRAIGHT_ENOUGH: float = 0.12
const PATIENCE: float = 5.0
## How quickly its side step gets going and stops, m/s per second.
const STEP_ACCELERATION: float = 3.0
const DOWN_AGAIN_SECONDS: float = 0.05
const ANSWER_LOUDNESS: float = 0.8

var beat: Beat = Beat.TURNING

var _far_howl: SoundSet

var _monster: Monster
var _body: DraggedBody
var _settings: HaulSettings
var _side: float
var _seconds: float = 0.0
var _step_speed: float = 0.0
var _howled_again: bool = false


func _init(monster: Monster, body: DraggedBody, settings: HaulSettings, side: float) -> void:
	_monster = monster
	_body = body
	_settings = settings
	_side = side
	_far_howl = monster.archetype.sounds.howl
	# From here on it howls an arm's length from your ear.
	monster.archetype.sounds.howl = HaulerBody.at_level(_far_howl, settings.near_howl_db)
	monster.archetype.howl_seconds = settings.howl_held_seconds


## Seconds since it sat down; 0 before.
func seated_for() -> float:
	return 0.0 if beat == Beat.TURNING else _seconds


func step(delta: float) -> void:
	_seconds += delta
	var along: Vector3 = _body.along()
	# Its side while it hauled you is the other one, seen along your legs.
	var aside: Vector3 = along.cross(Vector3.UP) * -_side
	if beat == Beat.TURNING:
		_take_place(along, aside, delta)
		return
	_monster.drive(Vector3.ZERO, _facing(along), delta)
	match beat:
		Beat.SETTLED:
			if _seconds >= _settings.howl_after:
				beat = Beat.HOWLING
				_monster.set_state(MonsterStateId.Id.HOWL)
		Beat.HOWLING:
			if not _howled_again and _seconds >= _settings.howl_after + _settings.second_howl_after:
				_howled_again = true
				Sounds.make(
					_monster.archetype.sounds.howl, _monster.get_world_position(), 1.0, 0, "a howl"
				)
			if _seconds >= _settings.howl_after + _monster.archetype.howl_seconds:
				beat = Beat.HEARD
				# It never got up: straight down again.
				_monster.archetype.lie_down_seconds = DOWN_AGAIN_SECONDS
				_sit()
		Beat.HEARD:
			if _seconds >= _settings.howl_after + _settings.answer_after:
				beat = Beat.ANSWERED
				var far: Vector3 = _monster.global_position + along * _settings.answer_distance
				Sounds.make(_far_howl, WorldOrigin.to_world(far), ANSWER_LOUDNESS, 0, "an answer")
	var looks_round: bool = beat == Beat.ANSWERED and _seconds >= _settings.look_back_after
	_turn_head(-deg_to_rad(_settings.max_head_yaw) * _side if looks_round else 0.0, delta)


## Off you first, sideways and as it stands, so that no leg of its comes near
## yours; then round, its head passing over you and its hind legs outside.
func _take_place(along: Vector3, aside: Vector3, delta: float) -> void:
	var seat: Vector3 = (
		_body.shoulders + along * _settings.sit_along + aside * _settings.sit_aside
	)
	var way: Vector3 = seat - _monster.global_position
	way.y = 0.0
	var left: float = way.length()
	_turn_head(0.0, delta)
	if left >= NEAR_ENOUGH and _seconds <= PATIENCE:
		var most: float = minf(_settings.step_off_speed, sqrt(2.0 * STEP_ACCELERATION * left))
		_step_speed = move_toward(_step_speed, most, STEP_ACCELERATION * delta)
		_monster.travel(way / left * _step_speed, delta)
		return
	var facing: float = _facing(along)
	_monster.drive(Vector3.ZERO, facing, delta)
	if absf(angle_difference(_monster.motor.facing, facing)) < STRAIGHT_ENOUGH or _seconds > PATIENCE:
		beat = Beat.SETTLED
		_seconds = 0.0
		var figure: MonsterFigure = _monster.get_node(^"Figure") as MonsterFigure
		(figure.expression as HaulExpression).doing = HaulExpression.Doing.SITTING
		_sit()


func _sit() -> void:
	_monster.set_state(MonsterStateId.Id.YIELD, Vector3.ZERO, MonsterStateId.YIELD_LYING)


func _facing(along: Vector3) -> float:
	return MonsterMotor.yaw_of(along) - _side * deg_to_rad(_settings.sit_facing)


func _turn_head(to: float, delta: float) -> void:
	_monster.head_yaw = lerpf(_monster.head_yaw, to, 1.0 - exp(-3.5 * delta))
