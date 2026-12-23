class_name StandingMan
extends Node3D
## One of the yard's three drones as the story has it: a Standing Man with a
## name on a brass plate, whose hum carries across the yard and sinks with
## every vent that is sealed. Knocked down, it goes over in plain sight and is
## hauled up again after a while that differs each time.
##
## It takes over the drone that stands where it stands itself, and lets it go
## as it was when the story leaves the yard. Everything lasting comes from
## the story's state: Peg, once down for good, is found lying. The host
## decides when one rises, as it does in free roam.

## How far from this node its drone may stand, m.
const NEAR: float = 1.0
const PEG: StringName = &"peg"
## Which way Peg lies, in her drone's space, for those who did not see it.
const PEG_LIES: StringName = &"lying.peg"
const DOWN: StringName = &"down"
const VENTS: Array[StringName] = [&"vent.two", &"vent.five", &"vent.six"]
const LAST_STEP: StringName = &"end_card"

## What the story and the compass call the place where it stands.
@export var place_id: StringName = &""
## As its plate has it.
@export var man_name: String = ""
@export var feel: StoryFeel
@export var land_sound: SoundSet
@export var plate_scene: PackedScene

## Its drone; null when nothing stands here. Set before it enters the tree,
## or found there.
var drone: TargetDummy

var _topple: Topple
var _plate: Node3D
## Which way it goes over, in the drone's own space.
var _fall_way: Vector3 = Vector3.FORWARD
var _free_roam: Dictionary[StringName, float] = {}
var _name_in_free_roam: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(StoryLevel.PLACE_GROUP)
	set_process(false)
	_topple = Topple.new(feel)
	if drone == null:
		drone = _find_drone()
	if drone == null:
		push_warning("No drone stands where %s should be" % man_name)
		return
	_take_over()
	EventBus.story_changed.connect(_on_story_changed.unbind(2))
	_fit_story()


func _exit_tree() -> void:
	if is_instance_valid(drone):
		_let_go()


func _process(delta: float) -> void:
	if _topple.step(delta):
		Sounds.make(land_sound, drone.get_damageable().get_world_position(), 1.0, 0, "a fall")
	_show_topple()
	set_process(_topple.is_moving())


func is_standing() -> bool:
	return drone != null and drone.get_damageable().is_alive()


## Which way it last went over, in its drone's own space.
func get_fall_way() -> Vector3:
	return _fall_way


## Host: it falls now, by nobody's doing.
func fall_on_cue() -> void:
	if is_standing():
		var damageable: Damageable = drone.get_damageable()
		Combat.damage_target(damageable.target_id, damageable.health, &"body", 0, _any_way())


## Whether it may get up again. Forbidden to while it is down, it stays down;
## allowed to, it does so after a while.
func set_may_rise(may_rise: bool) -> void:
	if drone != null:
		drone.may_rise = may_rise
		drone.rise_after(_time_down())


## Host: has it get up `seconds` from now, if it is down.
func rise_after(seconds: float) -> void:
	if drone != null:
		drone.rise_after(seconds)


func _find_drone() -> TargetDummy:
	for node: Node in get_tree().get_nodes_in_group(TargetDummy.GROUP):
		var found: TargetDummy = node as TargetDummy
		if found.global_position.distance_to(global_position) <= NEAR:
			return found
	return null


func _take_over() -> void:
	var hum: LoopingSound = drone.get_hum()
	_free_roam = {
		&"reach": hum.max_distance, &"full": hum.unit_size, &"level": hum.level_db,
	}
	hum.max_distance = feel.hum_reach
	hum.unit_size = feel.hum_full_distance
	hum.level_db = feel.hum_level_db
	hum.volume_db = feel.hum_level_db
	drone.hides_when_down = false
	var damageable: Damageable = drone.get_damageable()
	_name_in_free_roam = damageable.display_name
	damageable.display_name = man_name
	damageable.hit_taken.connect(_on_hit_taken)
	damageable.died.connect(_on_died)
	damageable.revived.connect(_on_revived)
	damageable.caught_up.connect(_on_caught_up)
	_plate = plate_scene.instantiate()
	drone.get_figure().add_child(_plate)
	(_plate.get_node("Name") as Label3D).text = man_name
	_on_caught_up()


func _let_go() -> void:
	var damageable: Damageable = drone.get_damageable()
	damageable.display_name = _name_in_free_roam
	damageable.hit_taken.disconnect(_on_hit_taken)
	damageable.died.disconnect(_on_died)
	damageable.revived.disconnect(_on_revived)
	damageable.caught_up.disconnect(_on_caught_up)
	_plate.queue_free()
	drone.get_figure().lean(Transform3D.IDENTITY)
	drone.hides_when_down = true
	var hum: LoopingSound = drone.get_hum()
	hum.max_distance = _free_roam[&"reach"]
	hum.unit_size = _free_roam[&"full"]
	hum.level_db = _free_roam[&"level"]
	hum.pitch_semitones = 0.0
	drone.may_rise = true
	drone.rise_after(drone.respawn_seconds)


## Takes on whatever the story says is so now.
func _on_story_changed() -> void:
	if is_inside_tree():
		_fit_story()


func _fit_story() -> void:
	drone.get_hum().pitch_semitones = _hum_pitch()
	if place_id != PEG:
		return
	var stays_down: bool = Story.state.flag(PEG) == DOWN
	if stays_down:
		drone.may_rise = false
		if is_standing():
			# Down since before this peer, or this yard, was here.
			drone.get_damageable().catch_up(0.0)
		if not _topple.is_moving():
			_fall_towards(Story.state.get_value(PEG_LIES, _fall_way))
			_topple.put(true)
			_show_topple()
	elif not drone.may_rise:
		set_may_rise(true)


func _hum_pitch() -> float:
	var steps: int = 1 if Story.state.flag(StoryState.STEP) == LAST_STEP else 0
	for vent: StringName in VENTS:
		if Story.state.flag(vent) == StoryState.LID_LIDDED:
			steps += 1
	return steps * feel.hum_step_semitones


func _time_down() -> float:
	return _rng.randf_range(feel.rise_after_least, feel.rise_after_most)


## A way to fall that nothing decides.
func _any_way() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _rng.randf_range(-PI, PI))


## It goes the way the round that felled it went.
func _on_hit_taken(_amount: float, _zone: StringName, direction: Vector3) -> void:
	_fall_towards(drone.global_basis.inverse() * direction)


## `way` is in the drone's own space; nothing changes for straight down.
func _fall_towards(way: Vector3) -> void:
	way.y = 0.0
	if way.is_zero_approx():
		return
	_fall_way = way.normalized()
	_topple.lying = deg_to_rad(
		lerpf(feel.lying_degrees, feel.lying_on_side_degrees, absf(_fall_way.x))
	)


func _on_died() -> void:
	drone.rise_after(_time_down())
	_topple.fall()
	set_process(true)


func _on_revived() -> void:
	_topple.rise()
	set_process(true)


## Found as it already was: nothing falls again for a newcomer.
func _on_caught_up() -> void:
	_topple.put(not is_standing())
	_show_topple()


func _show_topple() -> void:
	drone.get_figure().lean(tipped(_fall_way, _topple.angle, feel.foot_radius))


## Where something with a foot of `radius` m, standing at the origin, is once
## it has gone `angle` radians over towards `way` (level, a unit vector).
static func tipped(way: Vector3, angle: float, radius: float) -> Transform3D:
	if is_zero_approx(angle):
		return Transform3D.IDENTITY
	var turn: Basis = Basis(Vector3.UP.cross(way).normalized(), angle)
	var edge: Vector3 = way * radius
	return Transform3D(turn, edge - turn * edge)
