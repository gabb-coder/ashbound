class_name StoryDirectorWatch
extends RefCounted
## Where the crew is and what it sees, on the host, for StoryDirector: the
## part of StoryFacts that comes from the yard. Someone down still counts as
## living, as for StoryPacks; someone dead neither nears nor sees anything.
##
## A place is any Node3D in the group PLACES that says which it is as
## `place_id`, a property or metadata.

const PLACES: StringName = &"story_place"
const PLACE_ID: StringName = &"place_id"

var _director: Node
var _settings: StoryDirectorSettings
var _in_view: Dictionary[StringName, bool] = {}
var _looked_at: float = -INF


func _init(director: Node, settings: StoryDirectorSettings) -> void:
	_director = director
	_settings = settings


## Fills in what the crew is near and what it sees, as of facts.now.
func fill(facts: StoryFacts) -> void:
	var places: Dictionary[StringName, Node3D] = _places()
	var living: Array[Player] = _players(PlayerCondition.Kind.DOWNED)
	for id: StringName in places:
		for player: Player in living:
			var distance: float = player.global_position.distance_to(places[id].global_position)
			facts.near[id] = minf(facts.near.get(id, INF), distance)
	if absf(facts.now - _looked_at) >= _settings.look_seconds:
		_looked_at = facts.now
		_in_view.clear()
		for id: StringName in places:
			_in_view[id] = living.any(_sees.bind(places[id]))
	facts.in_view = _in_view


## Whether there is a crew and none of it is on their feet: nobody is left to
## pick anyone up.
func have_all_fallen() -> bool:
	return (
		_players(PlayerCondition.Kind.ALIVE).is_empty()
		and not _players(PlayerCondition.Kind.DEAD).is_empty()
	)


## The place `id`, or null.
func place(id: StringName) -> Node3D:
	return _places().get(id)


func _places() -> Dictionary[StringName, Node3D]:
	var found: Dictionary[StringName, Node3D] = {}
	for node: Node in _director.get_tree().get_nodes_in_group(PLACES):
		var id: Variant = node.get(PLACE_ID)
		if id == null:
			id = node.get_meta(PLACE_ID, &"")
		if node is Node3D and id != &"":
			found[StringName(id)] = node
	return found


## Every player here in no worse a condition than `worst`.
func _players(worst: PlayerCondition.Kind) -> Array[Player]:
	var found: Array[Player] = []
	for node: Node in _director.get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or not player.is_inside_tree():
			continue
		if Combat.player_health.get_condition(player.get_multiplayer_authority()) <= worst:
			found.append(player)
	return found


func _sees(player: Player, what: Node3D) -> bool:
	var eye: Vector3 = player.get_eye_position()
	var at: Vector3 = what.global_position + Vector3.UP * _settings.view_height
	if eye.distance_to(at) > _settings.view_distance:
		return false
	var look: Basis = Basis.from_euler(Vector3(player.get_pitch(), player.get_yaw(), 0.0))
	var off: float = (look * Vector3.FORWARD).angle_to(at - eye)
	if off > deg_to_rad(_settings.view_half_angle):
		return false
	return not WorldRay.is_blocked(what.get_world_3d().direct_space_state, eye, at)
