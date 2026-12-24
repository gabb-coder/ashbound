class_name TornCoat
extends Node3D
## The coat in the yard: a grown person's, empty, torn at the shoulder. Held
## (E), it has been looked at, once for the whole crew.

const KEY: StringName = &"coat"
const UNSEEN: StringName = &"unseen"
const SEEN: StringName = &"seen"
const HOLD: StringName = &"look.coat"

@export var look_seconds: float = 1.5
@export var cloth_sound: SoundSet

@onready var _hold: Holdable = $LookHold


func _ready() -> void:
	_hold.id = HOLD
	_hold.prompt = "Look at the coat"
	_hold.seconds = look_seconds
	_hold.is_open_to = func(_peer_id: int) -> bool: return Story.state.flag(KEY) == UNSEEN
	_hold.completed.connect(_on_looked_at)


func _on_looked_at(_peer_ids: PackedInt32Array) -> void:
	Sounds.make(
		cloth_sound, WorldOrigin.to_world(global_position), 1.0, 0, "turning the coat over"
	)
	if Story.is_host() and Story.state.flag(KEY) == UNSEEN:
		Story.change({KEY: SEEN})
