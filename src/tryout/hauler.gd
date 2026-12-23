class_name Hauler
extends Node
## The mind of the drag try-out's one fetcher. It comes out of the haze,
## circles, and comes in to whoever stands still for it; anyone who runs or
## shoots is left alone for a while and then tried again. Haul does the
## hauling; afterwards it sits down beside you and howls. It judges only by
## what can be seen and heard across flat, open ground: how you stand and
## move, and shots.
##
## Moves the animal once a tick through Monster.thinking, as the game's own
## mind does.

signal phase_changed(phase: Phase)

enum Phase { WATCHING, COMING, CIRCLING, CLOSING, BREATHING, HAULING, SEATED, LEAVING, DEAD }

## It gives up on hauling anyone once it is hurt below this share.
const HURT_ENOUGH: float = 0.45
## How often it may be stopped short by a hit, s.
const FLINCH_EVERY: float = 1.0
const TEAR_LOOSE_ACTIONS: Array[StringName] = [&"jump", &"fire"]

var settings: HaulSettings
var sounds: HaulSounds
var stillness: Stillness
## It is let loose with start().
var is_awake: bool = false

var phase: Phase = Phase.WATCHING
var phase_seconds: float = 0.0
## What it has already done in this phase, in order.
var _done: int = 0
var _wary: float = 0.0
var _flinch_left: float = 0.0
var _pace: float = 1.0
## How long it has stood looking at you, s.
var _stared: float = 0.0
var _haul: Haul
var _seat: HaulerSeat

var _way: HaulerWay
var _monster: Monster
var _player: Player
var _rider: HauledPlayer


## `lamp` is where the Standing Man is and `hot` hot ground to keep off (INF
## for none), in local space.
func _init(
	monster: Monster, player: Player, rider: HauledPlayer, tuning: HaulSettings,
	heard: HaulSounds, lamp: Vector3, hot: Vector3
) -> void:
	name = &"Hauler"
	_monster = monster
	_player = player
	_rider = rider
	settings = tuning
	sounds = heard
	stillness = Stillness.new(tuning)
	_way = HaulerWay.new(monster, player, tuning, lamp, hot)


func _ready() -> void:
	_monster.thinking.connect(_think)
	_monster.damageable.hit_taken.connect(_on_hit_taken)
	_monster.damageable.died.connect(_enter.bind(Phase.DEAD))
	EventBus.local_shot_fired.connect(
		func(_from: Vector3, _way: Vector3, _at: float) -> void: stillness.hear_shot()
	)


## Whether there is nobody out here to fetch: they are by the lamp already.
func is_by_the_lamp() -> bool:
	return _way.to_lamp().length() < settings.lamp_radius


## It ran from you or was shot at, and is keeping off.
func is_wary() -> bool:
	return _wary > 0.0


## Seconds it has been sitting beside you; 0 before.
func seated_for() -> float:
	return _seat.seated_for() if _seat != null else 0.0


## The haul under way or just done; null before the first.
func haul() -> Haul:
	return _haul


func _think(delta: float) -> void:
	if not is_awake:
		return
	phase_seconds += delta
	_wary = maxf(_wary - delta, 0.0)
	_flinch_left = maxf(_flinch_left - delta, 0.0)
	if _rider.is_free():
		var state: MovementState = _player.get_movement_state()
		stillness.step(
			state.get_horizontal_speed(), state.aim_amount, _player.is_grounded(), delta
		)
	match phase:
		Phase.WATCHING:
			_watch(delta)
		Phase.COMING:
			_way.look_at_player(delta)
			_way.go(_way.ring_point(0.0), settings.come_speed, delta)
			if _way.to_player().length() < settings.ring_radius * 1.4:
				_enter(Phase.CIRCLING)
		Phase.CIRCLING:
			_circle(delta)
		Phase.CLOSING:
			_close_in(delta)
		Phase.BREATHING:
			_breathe(delta)
		Phase.HAULING:
			_haul_on(delta)
		Phase.SEATED:
			_seat.step(delta)
		Phase.LEAVING:
			_way.look_at_player(delta)
			_way.go(_monster.global_position - _way.to_player(), settings.come_speed, delta)


## Far off in the haze: a shape, and a howl.
func _watch(delta: float) -> void:
	_way.look_at_player(delta)
	_monster.drive(Vector3.ZERO, MonsterMotor.yaw_of(_way.to_player()), delta)
	if _done == 0 and phase_seconds >= settings.watch_seconds:
		_done = 1
		_monster.set_state(MonsterStateId.Id.HOWL)
	elif _done == 1 and phase_seconds >= settings.watch_seconds + settings.after_howl_seconds:
		_enter(Phase.COMING)


## Paces on the side away from the lamp, watching you, until you let it come.
func _circle(delta: float) -> void:
	_way.look_at_player(delta)
	if stillness.scares():
		_shy_away()
	var off: float = _way.ring_angle()
	if absf(off) > deg_to_rad(settings.pace_angle):
		_pace = -signf(off)
	var ready: bool = (
		stillness.held_for >= settings.stare_after and _wary <= 0.0 and not is_by_the_lamp()
		and phase_seconds >= settings.circle_at_least
		and absf(off) < deg_to_rad(settings.pace_angle * 1.6)
		and _way.to_player().length() < settings.ring_radius * 1.5
	)
	if ready:
		# It stops, and looks, and then it comes.
		_stared += delta
		_set_look(MonsterStateId.Id.INVESTIGATE)
		_monster.drive(Vector3.ZERO, MonsterMotor.yaw_of(_way.to_player()), delta)
		if _stared >= settings.stare_seconds:
			_enter(Phase.CLOSING)
		return
	_stared = 0.0
	_set_look(MonsterStateId.Id.HUNT)
	var speed: float = settings.come_speed if is_wary() else settings.ring_speed
	_way.go(_way.ring_point(off + _pace * 0.35), speed, delta)


## Straight up to you, slower and slower, head low.
func _close_in(delta: float) -> void:
	_way.look_at_player(delta)
	if _is_put_off():
		return
	var way: Vector3 = _way.to_player()
	var left: float = way.length() - settings.stand_off
	var ease: float = smoothstep(0.0, settings.last_stretch, left)
	var speed: float = lerpf(settings.last_speed, settings.close_speed, ease)
	# It can stop by the time it is there.
	speed = minf(speed, sqrt(maxf(2.0 * 4.0 * left, 0.0)))
	_monster.drive(way.normalized() * speed, MonsterMotor.yaw_of(way), delta)
	if left < 0.12 and stillness.is_willing():
		_enter(Phase.BREATHING)


## The throat fills, the breath stops, and nothing moves.
func _breathe(delta: float) -> void:
	if _is_put_off():
		return
	_monster.head_yaw = lerpf(_monster.head_yaw, 0.0, 1.0 - exp(-10.0 * delta))
	_monster.drive(Vector3.ZERO, MonsterMotor.yaw_of(_way.to_player()), delta)
	if _monster.pose_time - _monster.state_started_at >= settings.held_until:
		_enter(Phase.HAULING)


func _haul_on(delta: float) -> void:
	if not _haul.has_grip and stillness.scares():
		# Gone, or a shot in its face, before its jaws closed.
		_shy_away()
		_enter(Phase.CIRCLING)
		return
	_haul.step(delta, _player.global_position)
	if _haul.is_done():
		_rider.lay_down(settings.propped_height)
		_seat = HaulerSeat.new(_monster, _rider.body, settings, _haul.side())
		_enter(Phase.SEATED)
	elif _haul.has_grip and _haul.gripped_for >= settings.tear_loose_after and _tears_loose():
		_rider.rise()
		_haul.let_go()
		_shy_away()
		_enter(Phase.CIRCLING)


## You ran, shot, aimed or walked off before it had you.
func _is_put_off() -> bool:
	if stillness.is_still() and not stillness.scares():
		return false
	if stillness.scares() or phase == Phase.BREATHING:
		_shy_away()
	_enter(Phase.CIRCLING)
	return true


func _tears_loose() -> bool:
	if GameState.menu_open:
		return false
	for action: StringName in TEAR_LOOSE_ACTIONS:
		if Input.is_action_just_pressed(action):
			return true
	return Input.is_action_pressed(&"sprint") and Input.is_action_pressed(&"move_forward")


func _shy_away() -> void:
	_wary = settings.wary_seconds
	stillness.reset()


func _enter(new_phase: Phase) -> void:
	if phase == new_phase or phase == Phase.DEAD:
		return
	phase = new_phase
	phase_seconds = 0.0
	_done = 0
	match new_phase:
		Phase.COMING, Phase.LEAVING:
			_set_look(MonsterStateId.Id.HUNT)
		Phase.CLOSING:
			_set_look(MonsterStateId.Id.SEARCH)
		Phase.BREATHING:
			var at_you: Vector3 = _way.to_player().normalized()
			_monster.set_state(MonsterStateId.Id.WINDUP, at_you, HaulerBody.LUNGE)
		Phase.HAULING:
			_haul = Haul.new(
				_monster, _rider, settings, sounds, _player.global_position, _way.lamp, _way.hot
			)
		Phase.DEAD:
			if not _rider.is_free():
				_rider.rise()
	phase_changed.emit(new_phase)


func _on_hit_taken(amount: float, _zone: StringName, direction: Vector3) -> void:
	if phase == Phase.DEAD or phase == Phase.LEAVING:
		return
	_shy_away()
	if phase == Phase.HAULING and _haul.has_grip:
		return
	if _flinch_left <= 0.0 and amount > 0.0:
		_flinch_left = FLINCH_EVERY
		var way: Vector3 = _monster.global_basis.inverse() * direction
		_monster.set_state(MonsterStateId.Id.STAGGER, way, MonsterStateId.STAGGER_LIGHT)
	if _monster.damageable.health < _monster.damageable.max_health * HURT_ENOUGH:
		_enter(Phase.LEAVING)
	elif phase != Phase.WATCHING:
		_enter(Phase.CIRCLING)


func _set_look(state: int) -> void:
	var flinching: bool = (
		_monster.state == MonsterStateId.Id.STAGGER
		and _monster.pose_time - _monster.state_started_at < _monster.archetype.light_stagger_seconds
	)
	if _monster.state != state and not flinching:
		_monster.set_state(state)
