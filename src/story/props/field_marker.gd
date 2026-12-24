class_name FieldMarker
extends Node3D
## A Standing Man out in the fields. He hums like the yard's three and goes
## over like them when he is shot down, but he does not get up by himself:
## somebody has to stand him up (E).
##
## Whether he stands is the story's (`man.one` = up, down), and he follows it
## both ways; a peer that finds it so shows it so, without a fall or a sound.
## Only the host writes it, and only once the story has it: in Chapter 1 it
## has not, and he gets up after a while like the men of the yard.

const UP: StringName = &"up"
const DOWN: StringName = &"down"
## Beside `man.<name>`: how far he has been raised, and which way he lies.
const PACKED: String = ".packed"
const LIES: String = ".lies"
const HOLD_PREFIX: String = "raise."
const TARGET_PREFIX: String = "field "

## His key in the story's state: `man.one`.
@export var man: StringName = &""
@export var feel: FieldMarkerFeel
## Heard only from nearby (FieldMarkerFeel.short_reach).
@export var hums_low: bool = false
## Silent until this cue has fired. Empty: he hums from the start.
@export var hums_from: StringName = &""
## Which way he lies when nobody has seen him fall, across the ground.
@export var lies_towards: Vector3 = Vector3.FORWARD

var _topple: Topple
var _fall_way: Vector3 = Vector3.FORWARD
var _is_held: bool = false
## Heaves of this lift that have been heard (FieldMarkerFeel.heaves).
var _heaved: int = 0
## How far up he was when he began to fall, 0 to 1.
var _falls_from: float = 1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var drone: TargetDummy = $Drone
@onready var _hold: Holdable = $RaiseHold


func _enter_tree() -> void:
	# The same on every peer, wherever the level hangs in the scene.
	var damageable: Damageable = $Drone/Damageable
	damageable.target_id = maxi(hash(TARGET_PREFIX + man), 1)


func _ready() -> void:
	_topple = Topple.new(feel.fall)
	var hum: LoopingSound = drone.get_hum()
	hum.max_distance = feel.short_reach if hums_low else feel.hum_reach
	hum.unit_size = feel.hum_full_distance
	hum.level_db = feel.hum_level_db
	hum.volume_db = feel.hum_level_db
	drone.hides_when_down = false
	drone.get_figure().shows_health = false
	_make_hold()
	var damageable: Damageable = drone.get_damageable()
	damageable.hit_taken.connect(_on_hit_taken)
	damageable.died.connect(_on_died)
	damageable.revived.connect(_on_revived)
	damageable.caught_up.connect(_on_caught_up)
	EventBus.story_changed.connect(_fit_story.unbind(2))
	EventBus.story_hold_changed.connect(_on_hold_changed)
	_fall_towards(lies_towards)
	_fit_story()
	_on_caught_up()


func _process(delta: float) -> void:
	if _is_held:
		_hear_heaves()
		var wanted: float = _topple.lying * (1.0 - smoothstep(0.0, 1.0, raised_now()))
		_topple.hold(lerpf(_topple.angle, wanted, 1.0 - exp(-feel.lift_rate * delta)))
	elif _topple.step(delta):
		_make_landing()
	_show_topple()
	set_process(_is_held or _topple.is_moving())


func is_standing() -> bool:
	return drone.get_damageable().is_alive()


## Whether the story speaks of him: from Chapter 2 on.
func is_told_of() -> bool:
	return Story.is_active() and Story.state.flag(man) != &""


## How far he has been stood up, 0 to 1, also while somebody is at it.
func raised_now() -> float:
	var kept: float = _raised()
	var hold: StoryHold = Story.get_hold(_hold.id)
	if hold == null:
		return kept
	var left: float = maxf(hold.ends_at - NetManager.session_time(), 0.0)
	return clampf(1.0 - left * hold.peer_ids.size() / feel.raise_seconds, kept, 1.0)


## How far over he is, radians.
func get_angle() -> float:
	return _topple.angle


func _make_hold() -> void:
	_hold.id = StringName(HOLD_PREFIX + String(man).get_slice(".", 1))
	_hold.prompt = "Stand him up"
	_hold.seconds = feel.raise_seconds
	_hold.most_holders = feel.most_raisers
	_hold.is_open_to = func(_peer_id: int) -> bool:
		return is_told_of() and Story.state.flag(man) == DOWN
	_hold.progress = _raised
	_hold.keep_progress = func(share: float) -> void:
		Story.change({StringName(man + PACKED): clampf(share, 0.0, 1.0)})
	_hold.completed.connect(_on_raised)


func _raised() -> float:
	return Story.state.get_value(StringName(man + PACKED), 0.0)


## Takes on what the story says is so.
func _fit_story() -> void:
	if not is_inside_tree():
		return
	var damageable: Damageable = drone.get_damageable()
	if is_told_of():
		drone.may_rise = false
		if Story.state.flag(man) == DOWN and is_standing():
			# Down since before this peer, or this chapter, was here.
			_fall_towards(Story.state.get_value(StringName(man + LIES), lies_towards))
			damageable.catch_up(0.0)
		elif Story.state.flag(man) == DOWN:
			_lie_as_told()
		elif Story.state.flag(man) == UP and not is_standing() and Story.is_host():
			Combat.restore_target(damageable.target_id)
	elif not drone.may_rise:
		drone.may_rise = true
	_fit_hum()


## Combat may have told a newcomer that he is down before the story says which
## way: he lies that way then, and nothing falls.
func _lie_as_told() -> void:
	var way: Vector3 = Story.state.get_value(StringName(man + LIES), _fall_way)
	if _is_held or _topple.is_moving() or way.is_equal_approx(_fall_way):
		return
	_fall_towards(way)
	_topple.put(true)
	_show_topple()


func _fit_hum() -> void:
	var is_awake: bool = (
		hums_from == &"" or Story.state.flag(StoryCue.flag_key(hums_from)) == StoryCue.FIRED
	)
	drone.get_hum().set_running(is_standing() and is_awake)


## Every peer is told; the host has him stand.
func _on_raised(_peer_ids: PackedInt32Array) -> void:
	Sounds.make(
		feel.raise_sound, WorldOrigin.to_world(global_position), 1.0, 0, "standing a man up"
	)
	if Story.is_host() and Story.state.flag(man) == DOWN:
		Story.change({man: UP, StringName(man + PACKED): 0.0})


func _on_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _from: float, _until: float, completed: bool
) -> void:
	if id != _hold.id:
		return
	var is_held: bool = not peer_ids.is_empty() and not completed and not is_standing()
	if _is_held and not is_held and not completed:
		# Let go of: he goes back down.
		_falls_from = 1.0 - _topple.angle / _topple.lying
		_topple.fall()
	if is_held and not _is_held:
		_heaved = floori(raised_now() * feel.heaves)
		if _hold.may_sound():
			_make_heave()
	_is_held = is_held
	set_process(true)


## The next heave begins as he comes so far up, not by the clock.
func _hear_heaves() -> void:
	var heave: int = mini(floori(raised_now() * feel.heaves), feel.heaves - 1)
	if heave > _heaved:
		_heaved = heave
		_make_heave()


func _make_heave() -> void:
	Sounds.make(
		feel.heave_sound, WorldOrigin.to_world(global_position), 1.0, 0, "heaving a man up"
	)


## He goes the way the round that felled him went.
func _on_hit_taken(_amount: float, _zone: StringName, direction: Vector3) -> void:
	_fall_towards(direction)


func _on_died() -> void:
	drone.rise_after(_rng.randf_range(feel.fall.rise_after_least, feel.fall.rise_after_most))
	_falls_from = 1.0
	_topple.fall()
	_fit_hum()
	set_process(true)
	if is_told_of() and Story.is_host():
		Story.change({
			man: DOWN, StringName(man + PACKED): 0.0, StringName(man + LIES): _fall_way,
		})


func _on_revived() -> void:
	_is_held = false
	_topple.rise()
	_fit_hum()
	set_process(true)


## Found as he already was: nothing falls again for a newcomer.
func _on_caught_up() -> void:
	_topple.put(not is_standing())
	_fit_hum()
	_show_topple()


## `way`: across the ground, in the world's space.
func _fall_towards(way: Vector3) -> void:
	way.y = 0.0
	if way.is_zero_approx():
		return
	_fall_way = way.normalized()
	var over: float = lerpf(
		feel.fall.lying_degrees, feel.fall.lying_on_side_degrees, absf(_way_in_figure().x)
	)
	_topple.lying = deg_to_rad(over) + _slope_towards(_fall_way)
	_hold.global_position = global_position + _fall_way * feel.hold_along + Vector3.UP * feel.hold_height


## Which way he falls as his figure has it, whichever way that faces.
func _way_in_figure() -> Vector3:
	return drone.global_basis.inverse() * _fall_way


## How far the ground falls away towards `way`, radians.
func _slope_towards(way: Vector3) -> float:
	if ChunkManager.active == null:
		return 0.0
	var here: Vector3 = WorldOrigin.to_world(global_position)
	var there: Vector3 = here + way * feel.slope_reach
	var drop: float = (
		ChunkManager.active.ground_height(here) - ChunkManager.active.ground_height(there)
	)
	return atan2(drop, feel.slope_reach)


func _make_landing() -> void:
	if _falls_from > feel.silent_landing:
		Sounds.make(
			feel.land_sound, WorldOrigin.to_world(global_position),
			maxf(_falls_from, feel.least_landing), 0, "a fall"
		)


func _show_topple() -> void:
	drone.get_figure().lean(
		StandingMan.tipped(_way_in_figure(), _topple.angle, feel.fall.foot_radius)
	)
