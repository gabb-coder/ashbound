class_name StoryCarry
extends RefCounted
## Where a lid that has been picked up is: with player `peer_id`, or, for 0,
## lying at `world_position` (canonical), turned to `yaw` (radians). For
## reading (Story.get_carry). A lid nobody has moved has none.

var peer_id: int
var world_position: Vector3
var yaw: float


func _init(carrier: int, at: Vector3, turned_to: float) -> void:
	peer_id = carrier
	world_position = at
	yaw = turned_to
