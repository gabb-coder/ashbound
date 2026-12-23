class_name Haul
extends RefCounted
## One haul from the spring to the Standing Man: the fetcher's body and the
## player's, moved together. The fetcher's teeth are kept on the coat, so the
## two can never drift apart: where it goes is worked out from where the
## player's shoulder is. Stepped once a physics tick by Hauler.

## How long it takes from meeting you to running ahead of you, s.
const SWING_ROUND_SECONDS: float = 0.55
## How far to the side of you it aims its spring, and how far short of you
## its feet are as its jaws close, m.
const SPRING_ASIDE: float = 0.34
const SPRING_SHORT: float = 1.3
## How quickly its head turns to you and away, and it steps back, per second.
const HEAD_RATE: float = 6.0
const STEP_RATE: float = 4.0
## In its look: when it blows at you, and when it looks up at the dark, s.
const SNIFFS: Array[float] = [0.55, 1.15]
const LOOKS_UP_AT: float = 1.75
## and how far it then turns its head away from you, degrees.
const LOOKS_OUT_YAW: float = -20.0
const EYES_PAST_SHOULDERS: float = 0.1

var pull: HaulPull
var route: HaulRoute
var has_grip: bool = false
var gripped_for: float = 0.0

var _monster: Monster
var _rider: HauledPlayer
var _settings: HaulSettings
var _sounds: HaulSounds
var _lamp: Vector3
var _hot: Vector3
var _side: float
var _sprung_from: Vector3
var _aim: Vector3
var _heading: Vector3
## What is left of where it was as it took hold, against where it hauls from.
var _offset: Vector3 = Vector3.ZERO
var _back: float = 0.0
var _next_lump: float = 0.0
var _next_scrape: float = 0.0
var _sniffed: int = 0


## `player_at`, `lamp` and `hot` are on the ground, in local space.
func _init(
	monster: Monster, rider: HauledPlayer, settings: HaulSettings, sounds: HaulSounds,
	player_at: Vector3, lamp: Vector3, hot: Vector3
) -> void:
	_monster = monster
	_rider = rider
	_settings = settings
	_sounds = sounds
	_lamp = lamp
	_hot = hot
	_sprung_from = monster.global_position
	_heading = _flat(player_at - _sprung_from).normalized()
	_side = HaulRoute.side_of(player_at, lamp, hot)
	_aim = (
		player_at + _heading.cross(Vector3.UP) * _side * SPRING_ASIDE - _heading * SPRING_SHORT
	)
	_aim.y = _sprung_from.y
	_monster.set_state(MonsterStateId.Id.STRIKE, _heading, HaulerBody.LUNGE)


func side() -> float:
	return _side


func is_done() -> bool:
	return has_grip and pull.beat == HaulPull.Beat.DONE


## Moves both on by a tick.
func step(delta: float, player_at: Vector3) -> void:
	if not has_grip:
		_spring(delta, player_at)
		return
	gripped_for += delta
	if gripped_for >= _settings.spring_seconds and _monster.state == MonsterStateId.Id.STRIKE:
		# Head down and hauling: the pose of a sniff, held.
		_monster.set_state(MonsterStateId.Id.ROAM, Vector3(0.0, MonsterStateId.SNIFF_PAUSE, 0.0))
	var gait: MonsterGait = (_monster.get_node(^"Figure") as MonsterFigure).gait
	var phase: float = gait.phase * TAU
	if pull.step(delta, sin(phase * 2.0)):
		_on_beat()
	var share: float = clampf(pull.speed / _settings.run_speed, 0.0, 1.0)
	_rider.speed = pull.speed
	var sway: Vector3 = Vector3(
		sin(phase) * _settings.sway_side, cos(phase * 2.0) * _settings.sway_up,
		-sin(phase) * deg_to_rad(_settings.sway_roll)
	)
	_rider.pull(route.point_at(pull.covered), sway * share)
	_mark_ground(share)
	_place_monster(delta)


## Whether you are fighting it: a jump, a shot or setting off at a run.
static func is_fought() -> bool:
	if GameState.menu_open:
		return false
	return (
		Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"fire")
		or (Input.is_action_pressed(&"sprint") and Input.is_action_pressed(&"move_forward"))
	)


## Its teeth are out of the coat, and its face is any Ashmaw's again.
func let_go() -> void:
	_expression().doing = HaulExpression.Doing.HUNTING
	has_grip = false


## Through the air past your shoulder, to close its jaws as it gets there.
func _spring(delta: float, player_at: Vector3) -> void:
	var t: float = _monster.pose_time - _monster.state_started_at
	var share: float = clampf(t / _settings.grip_at, 0.0, 1.0)
	# Faster all the way: it meets you at its fastest.
	var to: Vector3 = _sprung_from.lerp(_aim, share * share)
	_monster.motor.facing = MonsterMotor.yaw_of(_heading)
	_monster.travel(_flat(to - _monster.global_position) / delta, delta)
	if share >= 1.0:
		_take(player_at)


func _take(player_at: Vector3) -> void:
	has_grip = true
	# You may be in mid-jump: hauled along the ground all the same, which is
	# level here and what it stands on.
	player_at.y = _monster.global_position.y
	var way: Vector3 = _flat(_lamp - player_at)
	var to: Vector3 = _lamp - way.normalized() * _settings.lamp_gap
	to.y = player_at.y
	route = HaulRoute.new(player_at, _heading, to, _hot, _settings.vent_clearance)
	pull = HaulPull.new(_settings, route.length())
	_rider.begin(_monster.global_position + Vector3.UP, player_at.y)
	_expression().doing = HaulExpression.Doing.HAULING
	_offset = _monster.global_position - _hauling_place(route.direction_at(0.0))
	_rider.landed.connect(_on_landed, CONNECT_ONE_SHOT)


func _place_monster(delta: float) -> void:
	var way: Vector3 = route.direction_at(pull.covered)
	var looking: bool = pull.beat == HaulPull.Beat.LOOK
	var turned: float = _settings.haul_head_yaw
	if looking:
		turned = _to_your_face() if pull.beat_seconds < LOOKS_UP_AT else LOOKS_OUT_YAW
		if pull.beat_seconds > _settings.regrip_seconds - 0.55:
			turned = _settings.haul_head_yaw
	var wanted: float = deg_to_rad(turned) * _side
	_monster.head_yaw = lerpf(_monster.head_yaw, wanted, 1.0 - exp(-HEAD_RATE * delta))
	var steps_back: bool = looking and pull.beat_seconds < _settings.regrip_seconds - 0.7
	var back: float = _settings.look_step_back if steps_back else 0.0
	_back = lerpf(_back, back, 1.0 - exp(-STEP_RATE * delta))
	var settled: float = smoothstep(0.0, SWING_ROUND_SECONDS, gripped_for)
	var to: Vector3 = _hauling_place(way) + _offset * (1.0 - settled) - way * _back
	_monster.motor.facing = MonsterMotor.yaw_of(way)
	_monster.travel(_flat(to - _monster.global_position) / delta, delta)
	if looking:
		_look_over()


## Where its root is with its teeth in the shoulder of the coat, hauling
## along `way`.
func _hauling_place(way: Vector3) -> Vector3:
	var aside: Vector3 = way.cross(Vector3.UP) * _side
	var shoulder: Vector3 = _rider.body.shoulders + aside * _settings.grip_aside
	var jaws: Vector3 = HaulerBody.jaws(
		_monster.archetype, _settings, deg_to_rad(_settings.haul_head_yaw) * _side
	)
	var place: Vector3 = shoulder - Basis(Vector3.UP, MonsterMotor.yaw_of(way)) * jaws
	return Vector3(place.x, _monster.global_position.y, place.z)


## How far it turns its head to look at your face, degrees.
func _to_your_face() -> float:
	var pivot: Vector3 = _monster.global_transform * _monster.archetype.head_pivot
	var way: Vector3 = _rider.body.shoulders - _rider.body.along() * EYES_PAST_SHOULDERS - pivot
	var yaw: float = angle_difference(_monster.motor.facing, MonsterMotor.yaw_of(way))
	return clampf(rad_to_deg(yaw) * _side, 0.0, _settings.max_head_yaw)


## It blows at your face, twice, to see how you are.
func _look_over() -> void:
	if _sniffed < SNIFFS.size() and pull.beat_seconds >= SNIFFS[_sniffed]:
		_sniffed += 1
		_sounds.play(HaulSounds.Kind.SNIFF, _head())


func _on_landed() -> void:
	_sounds.play(HaulSounds.Kind.WINDED, _rider.body.shoulders)


func _on_beat() -> void:
	match pull.beat:
		HaulPull.Beat.HEAVE:
			_expression().doing = HaulExpression.Doing.HAULING
			_rider.height_wanted = _settings.held_height
			_rider.bump(0.9)
			_sounds.play(HaulSounds.Kind.HEAVE, _rider.body.shoulders)
		HaulPull.Beat.LOOK:
			_expression().doing = HaulExpression.Doing.LOOKING
			_rider.height_wanted = _settings.laid_height
			_sounds.play(HaulSounds.Kind.LET_GO, _head())
		HaulPull.Beat.ARRIVE:
			_rider.height_wanted = _settings.propped_height


## Lumps go by under your back, and the coat scrapes, by the ground covered.
func _mark_ground(share: float) -> void:
	if pull.covered >= _next_lump:
		# Never evenly spaced, and the same ground every time.
		var uneven: float = sin(pull.covered * 12.9898) * 0.5 + 0.5
		_next_lump = pull.covered + _settings.lump_spacing * lerpf(0.6, 1.5, uneven)
		_rider.bump(share * lerpf(0.45, 1.0, uneven))
		_sounds.play(HaulSounds.Kind.LUMP, _rider.body.shoulders, share * lerpf(0.4, 1.0, uneven))
	if pull.covered >= _next_scrape:
		_next_scrape = pull.covered + 0.4 + 0.16 * pull.speed
		_sounds.play(HaulSounds.Kind.SCRAPE, _rider.body.shoulders, lerpf(0.35, 1.0, share))


func _expression() -> HaulExpression:
	return (_monster.get_node(^"Figure") as MonsterFigure).expression as HaulExpression


func _head() -> Vector3:
	return _monster.hitboxes.get_hitbox(MonsterPose.HEAD).global_position


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
