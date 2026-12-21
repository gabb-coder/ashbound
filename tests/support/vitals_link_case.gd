class_name VitalsLinkCase
extends HealthCase
## Shared by the tests of PlayerVitalsLink on the real player scene, offline,
## with Combat's own PlayerHealth judging as the host. Players stand on a
## floor; a teammate is a player under another peer's authority, standing
## where the test puts it and known to the host there.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FLOOR_SIZE: Vector3 = Vector3(200.0, 1.0, 200.0)
const SETTLE_TICKS: int = 10
const TEAMMATE: int = 2
## Inside the 2 m trigger, and outside it but still inside the host's
## 2.5 m reach, from the local player's feet, m.
const IN_REACH: Vector3 = Vector3(1.5, 0.0, 0.0)
const OUT_OF_REACH: Vector3 = Vector3(2.3, 0.0, 0.0)
## Physics ticks for a change of layer or position to reach the search.
const SEARCH_TICKS: int = 3
const TICKS_PER_SECOND: int = 60

## Every downed teammate the local player was told is in reach, in order.
var announced: Array[int] = []
## What the players stand on. It does not follow the floating origin.
var floor_body: StaticBody3D


func before_each() -> void:
	super()
	WorldOrigin.reset()
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0)
	add_child_autofree(body)
	floor_body = body
	announced.clear()
	EventBus.local_revive_target_changed.connect(_on_local_revive_target_changed)


func after_each() -> void:
	EventBus.local_revive_target_changed.disconnect(_on_local_revive_target_changed)
	for action: StringName in [&"interact", &"fire"]:
		Input.action_release(action)
	super()
	WorldOrigin.reset()


func spawn(peer_id: int, at: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer_id)
	player.position = at
	add_child_autofree(player)
	return player


func spawn_local(at: Vector3 = Vector3.ZERO) -> Player:
	var player: Player = spawn(LOCAL, at)
	await ticks(SETTLE_TICKS)
	return player


## A downed teammate `peer_id`'s player standing `offset` from `me`, known to
## the host at the same place.
func downed_teammate_near(me: Player, offset: Vector3, peer_id: int = TEAMMATE) -> Player:
	var mate: Player = spawn(peer_id, me.global_position + offset)
	add_teammate(peer_id, me.get_world_position() + offset)
	put_down(peer_id)
	return mate


func ticks(count: int) -> void:
	for _tick: int in count:
		await get_tree().physics_frame


## What the host raised about revives, in order.
func revive_entries() -> Array[Array]:
	return raised.entries.filter(
		func(entry: Array) -> bool: return entry[0] == &"revive_progress_changed"
	)


func _on_local_revive_target_changed(target_peer_id: int) -> void:
	announced.append(target_peer_id)
