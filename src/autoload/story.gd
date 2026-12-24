extends Node
## The story, the same on every peer: how far it has got (StoryState), who
## holds or carries what right now, and which lines have been said. Only the
## host changes any of it; StoryMessages tells every peer, and each then
## fires the story_* signals of EventBus. It decides nothing itself.
##
## Offline this peer is the host of its own story. What a player holds or
## carries goes when they leave or fall, and for everyone as a session ends.
## A guest whose session ends goes on alone with the story as it last heard
## it.

## Host only: player `peer_id` starts (`holding`) or stops holding E on `id`,
## as far as they say. Whoever judges it answers with set_hold(). Also raised
## for one who leaves or falls while at it; if they are still listed then,
## they are taken off the hold with its times as they were.
signal hold_requested(peer_id: int, id: StringName, holding: bool)

## How far below where its carrier was a dropped lid may land, m.
@export var drop_reach: float = 50.0
## How far above their feet the ground is looked for from, m.
@export var drop_height: float = 0.5

## How far the story has got, for reading. Empty in free roam.
var state: StoryState:
	get:
		return _messages.state
	set(value):
		_messages.state = value
## Every line said so far, in order, each once. On a guest they are the
## host's, and it keeps them when it goes on alone. A saved state holds none,
## so continue_from() starts with none.
var lines_played: Array[StringName]:
	get:
		return _messages.lines.played
## Whether the menu of the scene being put in place starts closed. The menu
## reads it, and clears it.
var menu_starts_closed: bool = false
## Set as this peer goes on alone because its host left the story, for the
## card that says so. Whoever shows that clears it.
var host_left_card: bool = false

var _messages: StoryMessages = StoryMessages.new()
var _launcher: StoryLauncher = StoryLauncher.new()
var _ground: StoryGround = StoryGround.new()
## Whether a session is under way, and it is someone else's.
var _is_guest: bool = false
## Guest: what was played here before its session.
var _kind_before: GameState.WorldKind = GameState.WorldKind.FREE


func _init() -> void:
	_messages.name = "Messages"
	_messages.hold_asked.connect(hold_requested.emit)
	add_child(_messages)
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(_on_player_left)
	EventBus.player_downed.connect(_let_go)
	EventBus.session_started.connect(_on_session_started)
	EventBus.session_ended.connect(_on_session_ended)


func is_active() -> bool:
	return GameState.world_kind == GameState.WorldKind.STORY


## Whether this peer decides the story: the host, and also offline.
func is_host() -> bool:
	return NetRole.is_host(self)


## What is being done to `id`, or null.
func get_hold(id: StringName) -> StoryHold:
	return _messages.live.get_hold(id)


## Where lid `lid_id` is, or null while nobody has moved it.
func get_carry(lid_id: StringName) -> StoryCarry:
	return _messages.live.get_carry(lid_id)


## The lid `peer_id` carries, &"" for none.
func carried_by(peer_id: int) -> StringName:
	return _messages.live.carried_by(peer_id)


## Whether `peer_id` holds E on something or carries a lid: nobody fires then.
func has_hands_full(peer_id: int) -> bool:
	return _messages.live.has_hands_full(peer_id)


## Starts `chapter` from its beginning, in a fresh scene at the end of this
## frame (EventBus.story_loaded). Only while offline: friends join after.
## Returns whether it will.
func start_story(chapter: StringName = &"ch1") -> bool:
	host_left_card = false
	return _load(GameState.WorldKind.STORY, StoryState.new_story(chapter), [], true)


## Goes on from `saved`, whose moments are forgotten, as start_story().
## Refused, too, when it is of another version.
func continue_from(saved: StoryState) -> bool:
	if saved == null or saved.content_version != StoryState.CONTENT_VERSION:
		return false
	host_left_card = false
	return _load(GameState.WorldKind.STORY, saved, [], true)


## Leaves the story for free roam, as start_story().
func start_free_roam() -> bool:
	host_left_card = false
	return _load(GameState.WorldKind.FREE, StoryState.new(), [], true)


## Ends the story at once and leaves nothing of it, for whoever puts a scene
## of their own in Main's place while offline.
func forget() -> void:
	if NetManager.is_online():
		return
	host_left_card = false
	_put(GameState.WorldKind.FREE, StoryState.new(), [])


## Host only: `changes` (StoryState.is_sound) come to pass. Those that are so
## already are left out.
func change(changes: Dictionary) -> void:
	if not _may_write():
		return
	if not StoryState.is_sound(changes):
		push_warning("Not something a story can hold: %s" % changes)
		return
	var differ: Dictionary[StringName, Variant] = state.differing(changes)
	if not differ.is_empty():
		_messages._apply_changes.rpc(state.revision + 1, differ)


## Host only: line `line_id` is said from `starts_at`, session s.
func play_line(line_id: StringName, starts_at: float) -> void:
	if _may_write():
		_messages._play_line.rpc(line_id, starts_at)


## Host only: `id` is now being done by `peer_ids`, from `started_at` to
## `ends_at`, session s. Nobody ends it; `completed` ends it as done by them.
func set_hold(
	id: StringName, peer_ids: PackedInt32Array, started_at: float, ends_at: float, completed: bool
) -> void:
	if _may_write():
		_messages._set_hold.rpc(id, peer_ids, started_at, ends_at, completed)


## Host only: lid `lid_id` is now with player `peer_id`, or for 0 lies at
## `world_position` (canonical).
func set_carry(lid_id: StringName, peer_id: int, world_position: Vector3, yaw: float) -> void:
	if _may_write():
		_messages._set_carry.rpc(lid_id, peer_id, world_position, yaw)


## The local player starts (`holding`) or stops holding E on `id`. The host
## judges it; its answer is a story_hold_changed.
func request_hold(id: StringName, holding: bool) -> void:
	if _may_write():
		hold_requested.emit(multiplayer.get_unique_id(), id, holding)
	else:
		_messages.ask_hold(id, holding)


func _may_write() -> bool:
	return is_active() and is_host()


## `said`: the lines that have been said in it.
func _load(
	kind: GameState.WorldKind, new_state: StoryState, said: PackedStringArray, menu_closed: bool
) -> bool:
	if NetManager.is_online():
		return false
	var own: StoryState = new_state.copy()
	own.forget_moments()
	var prepare: Callable = func() -> void:
		_put(kind, own, said)
		menu_starts_closed = menu_closed
	return _launcher.replace_main(get_tree(), prepare, EventBus.story_loaded.emit)


func _put(kind: GameState.WorldKind, new_state: StoryState, said: PackedStringArray) -> void:
	GameState.world_kind = kind
	_ground.suit(kind)
	_messages.live.forget()
	_messages.lines.forget()
	_messages.lines.catch_up(said)
	state = new_state


## The roster can name a peer just before or after its connection exists.
func _on_player_joined(peer_id: int) -> void:
	if _may_write() and multiplayer.get_peers().has(peer_id):
		_messages.send_everything(peer_id)


func _on_player_left(peer_id: int) -> void:
	_let_go(peer_id)
	_messages.forget_peer(peer_id)


## Host: player `peer_id` stops all they were holding, and what they carried
## lies where they stood.
func _let_go(peer_id: int) -> void:
	if not _may_write():
		return
	for id: StringName in _messages.live.hold_ids():
		if _messages.live.is_holding(peer_id, id):
			hold_requested.emit(peer_id, id, false)
		if _messages.live.is_holding(peer_id, id):
			_take_off_hold(peer_id, id)
	var lid_id: StringName = carried_by(peer_id)
	if lid_id != &"":
		var carry: StoryCarry = get_carry(lid_id)
		var stood_at: Vector3 = carry.world_position
		if GameState.has_player_position(peer_id):
			stood_at = GameState.get_player_position(peer_id)
		set_carry(lid_id, 0, _ground_under(stood_at), carry.yaw)


func _take_off_hold(peer_id: int, id: StringName) -> void:
	var hold: StoryHold = get_hold(id)
	var others: PackedInt32Array = hold.peer_ids.duplicate()
	others.remove_at(others.find(peer_id))
	set_hold(id, others, hold.started_at, hold.ends_at, false)


## The ground below `world_position`, both canonical: someone who leaves or
## falls may be in the air.
func _ground_under(world_position: Vector3) -> Vector3:
	var above: Vector3 = WorldOrigin.to_local(world_position) + Vector3.UP * drop_height
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	var hit: Dictionary = WorldRay.cast(space, above, above + Vector3.DOWN * drop_reach)
	return world_position if hit.is_empty() else WorldOrigin.to_world(hit["position"])


func _on_session_started() -> void:
	_is_guest = not is_host()
	if _is_guest:
		_kind_before = GameState.world_kind
		_messages.live.forget()
		_messages.expect_host()


## Host: everyone has left the roster by now, and let go as they did. Guest:
## it goes on alone, unless the host's story never came.
func _on_session_ended(reason: StringName) -> void:
	var has_story: bool = is_active() and _messages.is_caught_up
	_messages.forget_session()
	if not _is_guest:
		return
	_is_guest = false
	_messages.live.forget()
	if has_story:
		host_left_card = reason == NetManager.END_HOST_DISCONNECTED
		var own: StoryState = state.copy()
		own.lift_unfinished_lids()
		_load(GameState.WorldKind.STORY, own, PackedStringArray(lines_played), host_left_card)
	elif is_active():
		GameState.world_kind = _kind_before
