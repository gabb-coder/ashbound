class_name HoldSearch
extends RefCounted
## Finds what a player could hold E on from where they stand and look, for
## that player's PlayerHandsLink on their own peer. Of several things it
## takes the one nearest to the middle of the view. What already has as many
## players at it as it takes is not offered to another.
##
## It goes by where the things' nodes are, not by the physics engine, so a
## move of the floating origin never loses one for a tick.

var _player: Player
var _settings: HoldSettings


func _init(player: Player, settings: HoldSettings) -> void:
	_player = player
	_settings = settings


## What the player could hold, or null. `eye` and `look` (a unit vector) are
## in local space. `current` is what they are holding already: they keep it
## wherever they look, and a little beyond its reach.
func find(eye: Vector3, look: Vector3, current: StringName) -> Holdable:
	var best: Holdable = null
	var best_angle: float = deg_to_rad(_settings.look_angle_degrees)
	for node: Node in _player.get_tree().get_nodes_in_group(&"holdables"):
		var thing: Holdable = node as Holdable
		if thing == null or not thing.is_visible_in_tree() or not _is_open(thing):
			continue
		var to_thing: Vector3 = thing.global_position - eye
		if thing.id == current and to_thing.length() <= thing.reach + _settings.keep_slack:
			return thing
		var angle: float = look.angle_to(to_thing)
		if to_thing.length() <= thing.reach and angle <= best_angle:
			best = thing
			best_angle = angle
	return best


func _is_open(thing: Holdable) -> bool:
	var peer_id: int = _player.get_multiplayer_authority()
	var hold: StoryHold = Story.get_hold(thing.id)
	if hold != null and not hold.peer_ids.has(peer_id) and hold.peer_ids.size() >= thing.most_holders:
		return false
	return Carry.hands_allow(peer_id, thing.id) and thing.is_open_to.call(peer_id)
