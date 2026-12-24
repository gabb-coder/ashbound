class_name WakeMarks
extends Node3D
## Whoever died out here wakes with drag marks leading up to them, from the
## way they fell. Nothing explains it yet. Every peer lays them by itself:
## who died where, and where they get up, all of them are told anyway. A peer
## that joins later sees no old ones. They look along it as they get up.
##
## The mark is for those who died in this chapter. Being brought to its start
## (PlayerCare.bring_everyone) leaves none, and nor does Chapter 1.

@export var places: ChapterPlaces
@export var feel: AcreFeel
## The chapter it is for.
@export var chapter: StringName = &""

## Where each lay as they died, canonical.
var _fell_at: Dictionary[int, Vector3] = {}
var _marks: Array[DragGroove] = []


func _ready() -> void:
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.player_left.connect(func(peer_id: int) -> void: _fell_at.erase(peer_id))


func get_marks() -> Array[DragGroove]:
	return _marks


## The heading (x, z) from which somebody was dragged to `at` who fell at
## `fell_at`: straight, or past what stands in the way. ZERO for no mark.
static func way_from(
	fell_at: Vector3, at: Vector3, standing: Array[Vector3], by: AcreFeel
) -> Vector2:
	var way: Vector2 = Vector2(fell_at.x - at.x, fell_at.z - at.z)
	if way.length() < by.mark_least + by.mark_short:
		return Vector2.ZERO
	way = way.normalized()
	var turns: int = floori(180.0 / by.mark_turn)
	for turn: int in turns * 2 + 1:
		# 0, 1, -1, 2, -2 and so on: the nearest way that is clear.
		var steps: int = ceili(turn / 2.0) * (1 if turn % 2 == 1 else -1)
		var tried: Vector2 = way.rotated(deg_to_rad(steps * by.mark_turn))
		if _is_clear(at, tried, standing, by):
			return tried
	return way


static func _is_clear(
	at: Vector3, way: Vector2, standing: Array[Vector3], by: AcreFeel
) -> bool:
	var here: Vector2 = Vector2(at.x, at.z)
	for thing: Vector3 in standing:
		var there: Vector2 = Vector2(thing.x, thing.z)
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(
			there, here + way * by.mark_short, here + way * by.mark_length)
		if nearest.distance_to(there) < by.mark_clear:
			return false
	return true


func _on_player_died(peer_id: int) -> void:
	if Story.state.flag(StoryState.CHAPTER) == chapter and GameState.has_player_position(peer_id):
		_fell_at[peer_id] = GameState.get_player_position(peer_id)


func _on_player_respawned(peer_id: int, at: Vector3) -> void:
	if not _fell_at.has(peer_id) or not is_inside_tree():
		return
	var fell_at: Vector3 = _fell_at[peer_id]
	_fell_at.erase(peer_id)
	# On to another chapter: nobody was dragged there.
	if Story.state.flag(StoryState.CHAPTER) != chapter:
		return
	var way: Vector2 = way_from(fell_at, at, places.at.values(), feel)
	if way == Vector2.ZERO or ChunkManager.active == null:
		return
	var length: float = minf(
		feel.mark_length, Vector2(fell_at.x - at.x, fell_at.z - at.z).length())
	var out: Vector3 = Vector3(way.x, 0.0, way.y)
	_lay(at + out * length, at + out * feel.mark_short)
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player != null and player.is_local() and player.get_multiplayer_authority() == peer_id:
			StoryStarts.turn(player, atan2(-way.x, -way.y))


func _lay(from: Vector3, to: Vector3) -> void:
	var mark: DragGroove = DragGroove.new()
	add_child(mark)
	mark.lay(DragGroove.along(from, to, func(x: float, z: float) -> float:
		return ChunkManager.active.ground_height(Vector3(x, 0.0, z))))
	_marks.append(mark)
	if _marks.size() > feel.marks_kept:
		(_marks.pop_front() as DragGroove).queue_free()
