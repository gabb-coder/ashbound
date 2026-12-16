extends Node
## Floating origin for the local peer.
##
## Scene positions are "local": relative to an origin that follows the local
## player. "World" positions are canonical and identical on every peer. Convert
## with to_world() before sending a position over the network and with
## to_local() after receiving one. Each peer has its own offset.

## Shader global that mirrors `offset`, for materials drawn in world space.
const SHADER_OFFSET_PARAMETER: StringName = &"world_origin_offset"

## Distance from the local origin at which the origin is moved to the player.
@export var shift_threshold: float = 512.0

## Canonical world position of the local origin. Kept in whole units so that
## repeated shifts never accumulate rounding error.
var offset: Vector3i = Vector3i.ZERO:
	set(value):
		offset = value
		RenderingServer.global_shader_parameter_set(SHADER_OFFSET_PARAMETER, Vector3(value))


func to_world(local_position: Vector3) -> Vector3:
	return local_position + Vector3(offset)


func to_local(world_position: Vector3) -> Vector3:
	return world_position - Vector3(offset)


func needs_shift(local_position: Vector3) -> bool:
	return local_position.length() > shift_threshold


## Call with the local player's position each physics frame. Moves the origin
## to the player when they are past the threshold, and returns whether it did.
func update_origin(local_player_position: Vector3) -> bool:
	if not needs_shift(local_player_position):
		return false
	var shift: Vector3i = Vector3i(local_player_position.round())
	offset += shift
	EventBus.world_origin_shifted.emit(Vector3(shift))
	return true


func reset() -> void:
	offset = Vector3i.ZERO
