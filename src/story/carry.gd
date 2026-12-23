class_name Carry
extends RefCounted
## What a player's hands are free for, and where a lid goes that they put
## down. Who carries which lid is the host's word: /root/Story.

## What a player asks to hold to put down the lid they carry. It has no
## Holdable.
const PUT_DOWN: StringName = &"put_down"
## Holds that begin with this are done with the lid in one's hands.
const WITH_LID_PREFIX: String = "set."
## How high above the feet the way ahead has to be clear, m.
const CHEST_HEIGHT: float = 0.8
## How far down the ground is looked for below a player in the air, m.
const LONGEST_DROP: float = 50.0


## Whether the hands of player `peer_id` leave them able to do `id`: with a
## lid in them nothing but set it, and without one anything else.
static func hands_allow(peer_id: int, id: StringName) -> bool:
	return String(id).begins_with(WITH_LID_PREFIX) == (Story.carried_by(peer_id) != &"")


## The Holdable called `id` in `tree`, or null.
static func find(tree: SceneTree, id: StringName) -> Holdable:
	for node: Node in tree.get_nodes_in_group(&"holdables"):
		var thing: Holdable = node as Holdable
		if thing != null and thing.id == id and not thing.is_queued_for_deletion():
			return thing
	return null


## Where a lid is put down by a player whose feet are at `feet` and who faces
## `yaw`, all in local space: on the ground ahead of them, nearer if a wall
## is in the way, and at their feet if there is no level ground ahead.
static func put_down_place(
	space: PhysicsDirectSpaceState3D, feet: Vector3, yaw: float, settings: HoldSettings
) -> Vector3:
	var chest: Vector3 = feet + Vector3.UP * CHEST_HEIGHT
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var reach: float = settings.put_down_distance
	var wall: Dictionary = WorldRay.cast(space, chest, chest + ahead * (reach + settings.put_down_room))
	if not wall.is_empty():
		reach = maxf(chest.distance_to(wall["position"]) - settings.put_down_room, 0.0)
	var over: Vector3 = chest + ahead * reach
	var down: Vector3 = Vector3.DOWN * (CHEST_HEIGHT + settings.put_down_step)
	var ground: Dictionary = WorldRay.cast(space, over, over + down)
	if ground.is_empty() or absf(ground["position"].y - feet.y) > settings.put_down_step:
		ground = WorldRay.cast(space, chest, chest + Vector3.DOWN * LONGEST_DROP)
	return feet if ground.is_empty() else ground["position"]
