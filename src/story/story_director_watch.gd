class_name StoryDirectorWatch
extends RefCounted
## Where the crew is and what it sees, on the host, for StoryDirector: the
## part of StoryFacts that comes from the yard. Someone down still counts as
## living, as for StoryPacks; someone dead neither nears nor sees anything.
##
## Another peer's player is where the host has them (GameState), not where they
## are drawn: put somewhere else, as when a chapter begins, the drawing stays
## behind until their first word from there.
##
## A place is any Node3D in the group PLACES that says which it is as
## `place_id`, a property or metadata.

const PLACES: StringName = &"story_place"
const PLACE_ID: StringName = &"place_id"

var _director: Node
var _settings: StoryDirectorSettings
var _in_view: Dictionary[StringName, bool] = {}
var _seen_from: Dictionary[StringName, float] = {}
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
			var distance: float = _place_of(player).distance_to(places[id].global_position)
			facts.near[id] = minf(facts.near.get(id, INF), distance)
	if absf(facts.now - _looked_at) >= _settings.look_seconds:
		_looked_at = facts.now
		_look_round(places, living)
	facts.in_view = _in_view
	facts.seen_from = _seen_from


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


## What each of `living` sees, and from how far.
func _look_round(places: Dictionary[StringName, Node3D], living: Array[Player]) -> void:
	_in_view.clear()
	_seen_from.clear()
	for id: StringName in places:
		_in_view[id] = false
		for player: Player in living:
			if _sees(player, places[id]):
				var distance: float = _place_of(player).distance_to(places[id].global_position)
				_in_view[id] = true
				_seen_from[id] = minf(_seen_from.get(id, INF), distance)


## Where `player`'s feet are, for the host.
func _place_of(player: Player) -> Vector3:
	var peer_id: int = player.get_multiplayer_authority()
	if player.is_multiplayer_authority() or not GameState.has_player_position(peer_id):
		return player.global_position
	return WorldOrigin.to_local(GameState.get_player_position(peer_id))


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
	var eye: Vector3 = player.get_eye_position() + _place_of(player) - player.global_position
	var at: Vector3 = what.global_position + Vector3.UP * _settings.view_height
	if eye.distance_to(at) > _settings.view_distance:
		return false
	var look: Basis = Basis.from_euler(Vector3(player.get_pitch(), player.get_yaw(), 0.0))
	var off: float = (look * Vector3.FORWARD).angle_to(at - eye)
	if off > deg_to_rad(_settings.view_half_angle):
		return false
	return not WorldRay.is_blocked(what.get_world_3d().direct_space_state, eye, at)
