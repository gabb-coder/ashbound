class_name HaulerSeat
extends RefCounted
## What the fetcher does once you are by the Standing Man: it steps off you,
## turns to the dark, sits down beside your legs and tells the others where
## you are. Somebody answers, a long way off; then it looks round at you.

enum Beat { TURNING, SETTLED, HOWLING, HEARD, ANSWERED }

const STEP_SPEED: float = 1.5
## It is there this near its place, m, and this near facing out, radians;
## or after this long, s, wherever it has got to.
const NEAR_ENOUGH: float = 0.3
const STRAIGHT_ENOUGH: float = 0.12
const PATIENCE: float = 4.0
## It turns the long way when the short one would sweep over your legs: past
## this much still to turn, by this much at a time, radians.
const WIDE_TURN: float = 1.75
const TURN_BY: float = 1.4
## Its place faces out, this much toward its own side.
const FACING_ASIDE: float = 0.12
const DOWN_AGAIN_SECONDS: float = 0.05
const ANSWER_LOUDNESS: float = 0.8

var beat: Beat = Beat.TURNING

var _far_howl: SoundSet

var _monster: Monster
var _body: DraggedBody
var _settings: HaulSettings
var _side: float
var _seconds: float = 0.0


func _init(monster: Monster, body: DraggedBody, settings: HaulSettings, side: float) -> void:
	_monster = monster
	_body = body
	_settings = settings
	_side = side
	_far_howl = monster.archetype.sounds.howl
	# From here on it howls an arm's length from your ear.
	monster.archetype.sounds.howl = HaulerBody.at_level(_far_howl, settings.near_howl_db)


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
	_monster.drive(Vector3.ZERO, _out(along, aside), delta)
	match beat:
		Beat.SETTLED:
			if _seconds >= _settings.howl_after:
				beat = Beat.HOWLING
				_monster.set_state(MonsterStateId.Id.HOWL)
		Beat.HOWLING:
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
	_turn_head(deg_to_rad(_settings.max_head_yaw) * _side if looks_round else 0.0, delta)


func _take_place(along: Vector3, aside: Vector3, delta: float) -> void:
	var seat: Vector3 = (
		_body.shoulders + along * _settings.sit_along + aside * _settings.sit_aside
	)
	var way: Vector3 = seat - _monster.global_position
	way.y = 0.0
	var near: bool = way.length() < NEAR_ENOUGH
	var out: float = _out(along, aside)
	var turn: float = angle_difference(_monster.motor.facing, out)
	var facing: float = out
	if absf(turn) > WIDE_TURN:
		facing = _monster.motor.facing - _side * TURN_BY
	_turn_head(0.0, delta)
	_monster.drive(Vector3.ZERO if near else way.normalized() * STEP_SPEED, facing, delta)
	if (near and absf(turn) < STRAIGHT_ENOUGH) or _seconds > PATIENCE:
		beat = Beat.SETTLED
		_seconds = 0.0
		var figure: MonsterFigure = _monster.get_node(^"Figure") as MonsterFigure
		(figure.expression as HaulExpression).doing = HaulExpression.Doing.SITTING
		_sit()


func _sit() -> void:
	_monster.set_state(MonsterStateId.Id.YIELD, Vector3.ZERO, MonsterStateId.YIELD_LYING)


func _out(along: Vector3, aside: Vector3) -> float:
	return MonsterMotor.yaw_of(along + aside * FACING_ASIDE)


func _turn_head(to: float, delta: float) -> void:
	_monster.head_yaw = lerpf(_monster.head_yaw, to, 1.0 - exp(-3.5 * delta))
