class_name ChapterArrival
extends Node
## What a peer does for its own player when the host goes on to another
## chapter in the scene they are in: fills their weapon, which nobody else
## keeps count of, and turns them the way the chapter starts as the host puts
## them there (PlayerCare.bring_everyone).

var _chapter: StringName = &""
var _is_awaited: bool = false


func _ready() -> void:
	_chapter = Story.state.flag(StoryState.CHAPTER)
	EventBus.story_step_changed.connect(_on_step_changed)
	EventBus.player_respawned.connect(_on_player_respawned)


func _on_step_changed(chapter: StringName, _step: StringName) -> void:
	if chapter == _chapter or not is_inside_tree():
		return
	var goes_on: bool = _chapter != &""
	_chapter = chapter
	var player: Player = _own_player()
	if goes_on and player != null:
		_is_awaited = true
		player.refill_weapon()


## PlayerVitalsLink has put them there by now, or will in this frame: which
## of the two is heard first changes nothing.
func _on_player_respawned(peer_id: int, at: Vector3) -> void:
	if not _is_awaited or not is_inside_tree():
		return
	var player: Player = _own_player()
	if player == null or player.get_multiplayer_authority() != peer_id:
		return
	_is_awaited = false
	StoryStarts.face(player, at)


func _own_player() -> Player:
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player != null and player.is_local() and player.is_inside_tree():
			return player
	return null
