class_name HoldSound
extends Node
## What is heard while somebody holds E on its parent, a Holdable: begun as
## the hold begins, on every peer that is told of it, and again and again for
## as long as the hands are at it. Whoever lets go falls silent with it, and
## tapping E is no louder than holding it (Holdable.may_sound, REST).

## Nothing begins this short a time before the hold is over, s.
const LEAST_LEFT: float = 0.35
## Let go, it is quiet for so long at the least, s, and longer each time it is
## let go again: tapping E does not rattle, and who takes hold again in earnest
## is heard (Holdable.was_cut_short).
const REST: float = 0.3

var sound: SoundSet
## Begins again so long after it began last, s; 0 for only once.
var again_after: float = 0.0
## Whether the end of the work ends it too: two pairs of hands are done before
## a sound as long as one pair needs is over.
var ends_with_work: bool = false
## Who makes it, as Sounds.make() names it in its warnings.
var maker: String = ""

var _heard: int = 0
## Taken hold of again so soon that it may not sound yet; it will as it may.
var _is_waiting: bool = false
## It has been heard in the hold that is on now.
var _is_sounding: bool = false
var _made_at: Vector3 = Vector3.ZERO

@onready var _hold: Holdable = get_parent()


## Has `hold` heard from its first moment on.
static func put_on(
	hold: Holdable, with: SoundSet, called: String, again: float = 0.0
) -> HoldSound:
	var made: HoldSound = HoldSound.new()
	made.name = "Sound"
	made.sound = with
	made.maker = called
	made.again_after = again
	hold.add_child(made)
	return made


func _ready() -> void:
	set_process(false)
	EventBus.story_hold_changed.connect(_on_hold_changed)


func _process(_delta: float) -> void:
	var held: StoryHold = Story.get_hold(_hold.id)
	if held == null:
		set_process(false)
		return
	var has_time: bool = held.ends_at - NetManager.session_time() >= LEAST_LEFT
	var due: int = _due_since(held.started_at)
	if due > _heard:
		_heard = due
		if has_time:
			_make()
	elif _is_waiting and has_time and _hold.may_sound():
		_make()


## How many times it was to begin again by now, in a hold from `started_at`.
func _due_since(started_at: float) -> int:
	return maxi(floori((NetManager.session_time() - started_at) / again_after), 0) if again_after > 0.0 else 0


func _on_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, from: float, _until: float, completed: bool
) -> void:
	if id != _hold.id or not is_inside_tree():
		return
	var is_held: bool = not peer_ids.is_empty() and not completed
	if is_held:
		# Somebody may only have joined in.
		_heard = _due_since(from)
		_is_waiting = not _is_sounding
		if _is_waiting and _hold.may_sound():
			_make()
	elif not completed or ends_with_work:
		Sounds.cut(sound, _made_at)
		if _is_sounding and not completed:
			_hold.was_cut_short(REST)
	_is_sounding = is_held and not _is_waiting
	set_process(is_held and (again_after > 0.0 or _is_waiting))


func _make() -> void:
	_made_at = WorldOrigin.to_world(_hold.global_position)
	Sounds.make(sound, _made_at, 1.0, 0, maker)
	_is_waiting = false
	_is_sounding = true
