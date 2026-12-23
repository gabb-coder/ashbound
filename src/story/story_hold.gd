class_name StoryHold
extends RefCounted
## Something being done by holding E: who is at it, and from when until when,
## s on the session clock. For reading (Story.get_hold).

var peer_ids: PackedInt32Array
var started_at: float
var ends_at: float


func _init(by: PackedInt32Array, from: float, until: float) -> void:
	peer_ids = by
	started_at = from
	ends_at = until
