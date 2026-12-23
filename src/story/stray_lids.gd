class_name StrayLids
extends Node
## Host: brings a lid back that was left lying far out and nobody is near any
## more. There are just as many lids as vents, so one lost in the hills,
## where its carrier fell or left the session, would be the end of the story.
## It is found beside the sledge again. A child of the story's level.
##
## A lid in someone's hands is theirs, wherever they take it.

## How often the lids are looked after, s.
const LOOK_SECONDS: float = 1.0

@export var feel: StoryFeel

## How long each lid has been left alone out there, s.
var _alone_for: Dictionary[StringName, float] = {}
var _look_in: float = LOOK_SECONDS


func _physics_process(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_SECONDS
		look_after(LOOK_SECONDS)


## `seconds` have gone by since the last time.
func look_after(seconds: float) -> void:
	if not Story.is_active() or not Story.is_host():
		return
	var level: StoryLevel = get_parent() as StoryLevel
	for index: int in level.get_lid_count():
		var lid: Lid = level.get_lid(index)
		if not _is_astray(lid.get_place(), level):
			_alone_for.erase(lid.lid_id)
			continue
		_alone_for[lid.lid_id] = _alone_for.get(lid.lid_id, 0.0) + seconds
		if _alone_for[lid.lid_id] >= feel.stray_seconds:
			_alone_for.erase(lid.lid_id)
			var spot: Node3D = level.get_sledge().get_spot(index)
			var at: Vector3 = WorldOrigin.to_world(spot.global_position)
			Story.set_carry(lid.lid_id, 0, at, spot.global_rotation.y)


func _is_astray(place: LidPlace, level: StoryLevel) -> bool:
	if place.kind != LidPlace.Kind.GROUND:
		return false
	for id: StringName in [Sledge.PLACE_ID] + LidPlace.VENTS:
		var at: Vector3 = WorldOrigin.to_world(level.get_place(id).global_position)
		if at.distance_to(place.world_position) <= feel.stray_distance:
			return false
	return not _is_anyone_near(place.world_position)


## Someone down may yet be picked up beside it.
func _is_anyone_near(world_position: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or not player.is_inside_tree():
			continue
		var peer_id: int = player.get_multiplayer_authority()
		if Combat.player_health.get_condition(peer_id) == PlayerCondition.Kind.DEAD:
			continue
		if player.get_world_position().distance_to(world_position) <= feel.stray_company:
			return true
	return false
