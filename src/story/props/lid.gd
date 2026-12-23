class_name Lid
extends StaticBody3D
## One of the three folded steel lids. Where it is and what it looks like
## there follow from the story (LidPlace): in its rack on the sledge, in
## someone's hands (then this draws nothing; whoever carries it does), lying
## folded on the ground, or open on a vent. A lid that has just been set is
## seen and heard to drop and be thrown open; one set a while ago simply
## lies there.
##
## It stops rounds. People walk over one that lies flat, and round one that
## stands on the sledge.

const GROUP: StringName = &"story_lids"
## The drawing layer lids are on, so that a fire under one does not light it
## from above.
const DRAWING_LAYER: int = 1 << 10
const GRAVITY: float = 9.8
## How far from where a lid was someone can be who has just picked it up, m.
const PICK_UP_REACH: float = 5.0
const HALF: float = LidMesh.HALF_WIDTH
const T: float = LidMesh.LEAF_THICKNESS

@export var lid_id: StringName = &""
@export var feel: StoryFeel
@export var ring_sound: SoundSet
@export var drag_sound: SoundSet

## Where it stands on the sledge. Set by the story level.
var rack: Node3D
## The vents by id. Set by the story level.
var vents: Dictionary[StringName, Vent] = {}

var _place: LidPlace = LidPlace.new()
var _opening_for: float = INF
## The slams that have been heard of those it makes as it opens.
var _slams: int = 0
var _figure: LidFigure = LidFigure.new()
var _shape: BoxShape3D = BoxShape3D.new()

@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var _take_hold: Holdable = $TakeHold


func _ready() -> void:
	add_to_group(GROUP)
	add_child(_figure)
	_figure.set_visual_layers(DRAWING_LAYER)
	_collider.shape = _shape
	_take_hold.id = StringName("take." + lid_id)
	_take_hold.prompt = "Take a lid"
	_take_hold.seconds = feel.take_seconds
	_take_hold.is_open_to = _may_take
	_take_hold.completed.connect(_on_taken)
	EventBus.story_changed.connect(_on_story_changed)
	EventBus.story_carry_changed.connect(_on_carry_changed)
	EventBus.story_hold_changed.connect(_on_hold_changed)


func _process(delta: float) -> void:
	_opening_for += delta
	_show_opening()
	if _opening_for >= feel.lid_open_seconds():
		set_process(false)


func get_place() -> LidPlace:
	return _place


func get_holdable() -> Holdable:
	return _take_hold


## Is at once where the story has it, with nothing seen or heard of how it
## got there.
func settle() -> void:
	_opening_for = INF
	_slams = _slam_times().size()
	_go()


## Whether it is there for somebody to take: on the sledge or on the ground.
func is_free() -> bool:
	return _place.kind == LidPlace.Kind.SLEDGE or _place.kind == LidPlace.Kind.GROUND


func _may_take(peer_id: int) -> bool:
	return is_free() and Story.carried_by(peer_id) == &""


func _on_taken(peer_ids: PackedInt32Array) -> void:
	if Story.is_host() and not peer_ids.is_empty() and _may_take(peer_ids[0]):
		Story.set_carry(lid_id, peer_ids[0], WorldOrigin.to_world(global_position), global_rotation.y)


func _on_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _from: float, _until: float, completed: bool
) -> void:
	if is_inside_tree() and id == _take_hold.id and not peer_ids.is_empty() and not completed:
		if _take_hold.may_sound():
			_make(drag_sound, 0.6)


func _on_carry_changed(moved: StringName, _peer: int, _at: Vector3, _yaw: float) -> void:
	if moved != lid_id or not is_inside_tree():
		return
	var before: LidPlace.Kind = _place.kind
	_go()
	if before == LidPlace.Kind.CARRIED and _place.kind == LidPlace.Kind.GROUND:
		_make(ring_sound, feel.lay_down_loudness)


func _on_story_changed(key: StringName, _value: Variant) -> void:
	if not String(key).begins_with("vent.") or not is_inside_tree():
		return
	var before: StringName = _place.vent
	_go()
	if _place.vent == before or _place.vent == &"":
		return
	_opening_for = StoryClock.since(StringName(_place.vent + Vent.MOMENT))
	if _opening_for > feel.fresh_seconds or Story.state.flag(_place.vent) != StoryState.LID_SET:
		settle()
		return
	_slams = 0
	_show_opening()
	set_process(true)


## Takes its place, all the way open if that is on a vent.
func _go() -> void:
	_place = LidPlace.of(lid_id, Story.state, Story.get_carry(lid_id))
	var is_carried: bool = _place.kind == LidPlace.Kind.CARRIED
	visible = not is_carried
	collision_layer = PhysicsLayers.HITBOX
	match _place.kind:
		LidPlace.Kind.SLEDGE:
			if rack != null:
				global_transform = rack.global_transform
			collision_layer = PhysicsLayers.WORLD
		LidPlace.Kind.CARRIED:
			collision_layer = 0
		LidPlace.Kind.GROUND:
			var turn: Basis = Basis(Vector3.UP, _place.yaw)
			global_transform = Transform3D(turn, WorldOrigin.to_local(_place.world_position))
		LidPlace.Kind.VENT:
			var vent: Vent = vents.get(_place.vent)
			if vent != null:
				global_transform = vent.get_lid_transform()
	_fit_shape()
	_show_opening()


func _fit_shape() -> void:
	var is_open: bool = _place.kind == LidPlace.Kind.VENT
	var width: float = HALF * 2.0 if is_open else HALF
	var height: float = T if is_open else 4.0 * T
	_shape.size = Vector3(width, height, width)
	_collider.position.y = height * 0.5
	_take_hold.position.y = height * 0.5


func _show_opening() -> void:
	if _place.kind != LidPlace.Kind.VENT:
		_figure.position = Vector3.ZERO
		_figure.fold(0.0, 0.0)
		return
	var fallen: float = 0.5 * GRAVITY * _opening_for * _opening_for
	_figure.position = Vector3.UP * maxf(feel.lid_drop - fallen, 0.0)
	_figure.fold(
		clampf((_opening_for - feel.first_fold_at) / feel.first_fold_seconds, 0.0, 1.0),
		clampf((_opening_for - feel.second_fold_at) / feel.second_fold_seconds, 0.0, 1.0),
	)
	var times: PackedFloat32Array = _slam_times()
	while _slams < times.size() and _opening_for >= times[_slams]:
		var share: float = 1.0 if _slams == 0 else feel.fold_loudness
		_slams += 1
		var vent: Vent = vents.get(_place.vent)
		_make(ring_sound, share * (vent.ring_loudness if vent != null else 1.0))


## When it strikes as it opens, s after it was set: dropped, and each half
## thrown over.
func _slam_times() -> PackedFloat32Array:
	return [
		sqrt(2.0 * feel.lid_drop / GRAVITY),
		feel.first_fold_at + feel.first_fold_seconds,
		feel.second_fold_at + feel.second_fold_seconds,
	]


func _make(sound: SoundSet, loudness: float) -> void:
	Sounds.make(sound, WorldOrigin.to_world(global_position), loudness, 0, "a lid")
