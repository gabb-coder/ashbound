class_name GroundVeil
extends CanvasLayer
## Darkness over the world while its ground is not there yet: when the game
## starts, when joining a session brings another world, and when this peer's
## player is put down somewhere far off. It drops at once and lifts slowly,
## as soon as the ground round the player is solid and drawn, and all that
## stands on it near him (SceneryViewSettings.READY_GROUP, first_sight()). What
## stands further off comes in the time after, the largest first: waiting for
## that too took eleven seconds. Much of it still comes while this lifts, for
## nobody sees how long a frame in the dark takes.
##
## It drops for a new chapter of the story too, in the frame the light changes
## in, and then stays for a while even where the ground is there.
##
## The world goes on under it, and new ground is made much faster
## (ChunkManager.is_covered). It lies under the HUD and the menus.

## A frame that took longer counts as this long, s: after a hitch the veil is
## still down for some frames.
const LONGEST_FRAME: float = 0.1

## How long it takes to lift, s.
@export var lift_seconds: float = 0.8
## This peer's player has been put down somewhere else, rather than got there,
## when it moves further than this between two frames, m.
@export var put_down_distance: float = 40.0
## Least time it stays down when a new chapter begins, s: the sky's light and
## the reflections take some frames to follow.
@export var chapter_seconds: float = 0.6

var _is_down: bool = true
## Where the own player was last seen, canonical; INF before it ever was.
var _last_seen_at: Vector3 = Vector3.INF
## Time it still has to stay down, whatever is there, s.
var _hold: float = 0.0
## The chapter last heard of.
var _chapter: StringName = &""

@onready var _cover: ColorRect = $Cover


func _ready() -> void:
	add_to_group(SceneryViewSettings.COVER_GROUP)
	# A story that starts afresh is in its chapter before this scene is made.
	_chapter = Story.state.flag(StoryState.CHAPTER)
	EventBus.ground_seed_changed.connect(_on_world_changed)
	# The story's levelled places come and go with it.
	EventBus.world_kind_changed.connect(_on_kind_changed)
	EventBus.story_step_changed.connect(_on_step_changed)
	_tell_ground()


func _process(delta: float) -> void:
	_hold = maxf(_hold - minf(delta, LONGEST_FRAME), 0.0)
	var player_at: Vector3 = _own_position()
	# While a session starts or ends this peer has no player for a moment. What
	# it saw last stays.
	if player_at.is_finite():
		if _is_down or player_at.distance_to(_last_seen_at) > put_down_distance:
			_is_down = _hold > 0.0 or not _is_ground_there(player_at)
		_last_seen_at = player_at
	_cover.color.a = 1.0 if _is_down else move_toward(_cover.color.a, 0.0, delta / lift_seconds)
	_cover.visible = _cover.color.a > 0.0
	_tell_ground()


## Whether the player cannot see the world at all.
func is_down() -> bool:
	return _is_down


## How much of the world it hides, 0 to 1 (SceneryViewSettings.COVER_GROUP).
func cover_share() -> float:
	return _cover.color.a


func _is_ground_there(player_at: Vector3) -> bool:
	var solid: ChunkManager = ChunkManager.active
	var drawn: TerrainView = TerrainView.active
	return (
		(solid == null or solid.is_ready_round(player_at))
		and (drawn == null or drawn.is_ready_round(player_at))
		and get_tree().get_nodes_in_group(SceneryViewSettings.READY_GROUP).all(
			func(view: Node) -> bool: return view.call(&"is_ready_round", player_at))
	)


func _tell_ground() -> void:
	if ChunkManager.active != null:
		ChunkManager.active.is_covered = _is_down


func _own_position() -> Vector3:
	var peer_id: int = NetManager.local_player_id()
	if not GameState.has_player_position(peer_id):
		return Vector3.INF
	return GameState.get_player_position(peer_id)


func _on_world_changed(_seed: int) -> void:
	_drop()


func _on_kind_changed(kind: int) -> void:
	# The next story may begin with the chapter this one ended in.
	if kind != GameState.WorldKind.STORY:
		_chapter = &""
	_drop()


func _on_step_changed(chapter: StringName, _step: StringName) -> void:
	if chapter == _chapter:
		return
	_chapter = chapter
	_hold = chapter_seconds
	_drop()


func _drop() -> void:
	_is_down = true
	_cover.color.a = 1.0
	_cover.visible = true
