class_name LandAhead
extends Node
## Works out ahead of time what stands on the land round every player, as far as
## a round flies. Every peer flies every round, its own player's and the others',
## and the host judges them: far from what is loaded one would otherwise be the
## first to cross land this peer knows nothing of, which would be worked out a
## whole chunk at a time inside a physics tick. Only planned: no bodies and
## nothing drawn, and of what stands there nothing changes by its being known.
##
## Belongs to a ChunkManager. First comes the land this peer's own player looks
## at, then what is round the others: that gets GroundStreaming.planned_budget
## however busy the frame is. The rest round its own player its SceneryView is at
## work on too, for what it draws; for that there is only what the frame's time
## for new ground has left once all that is solid or drawn has had its share.
##
## A round may still be fired before its land is known, soon after a world is
## shown. Then the chunks on its way go before all else until it lands
## (GroundStreaming.planned_hurry): it takes several ticks to each. One it
## reaches too early is finished on the spot, from what has been done of it
## (FarScenery): no round ever flies through land as though that were empty.

## After every view that lives on the same time (ChunkManager.frame_deadline).
const LAST: int = 100
const NONE: int = -1
## Whoever turns less than this (its cosine) is still looking the same way.
const SAME_WAY: float = 0.99

var _streaming: GroundStreaming
var _plan: SceneryPlan
## Whom it was last worked out for what is missing: the chunks this peer's own
## player (if there is one) and the others were in, and how far round those.
var _own_in: Array[Vector2i] = []
var _others_in: Array[Vector2i] = []
var _others_within: float = 0.0
## All that is to be known, whether it is yet or not, and whether it is for one
## of the others.
var _wanted: Dictionary[Vector2i, bool] = {}
## Chunks still to be planned, the nearest first; which of them is next, and
## whether that is worth more than the time that is left over.
var _missing: Array[Vector2i] = []
var _next: int = NONE
var _is_pressing: bool = false
## Chunks a round in flight will cross, in the order it reaches them.
var _awaited: Array[Vector2i] = []
## Work that has been begun and is not done yet.
var _begun: Dictionary[Vector2i, SceneryJob] = {}
## What a chunk's offset from a player's may be, the nearest first.
var _offsets: Array[Vector2i] = []
## From where this peer's player looks, x and z, and which way: a unit vector, or
## nothing.
var _eye: Vector2 = Vector2.ZERO
var _toward: Vector2 = Vector2.ZERO


func _init() -> void:
	process_priority = LAST


func _enter_tree() -> void:
	Combat.rounds.round_launched.connect(_on_round_launched)


func _exit_tree() -> void:
	Combat.rounds.round_launched.disconnect(_on_round_launched)
	_end_work()


func _process(_delta: float) -> void:
	var began: int = Time.get_ticks_usec()
	var land: ChunkManager = get_parent()
	follow(
		land.scenery, GroundUsers.own_position(land.terrain),
		GroundUsers.other_positions(land.terrain), land.streaming
	)
	if WorldRay.far_scenery != null and ChunkManager.active == land:
		WorldRay.far_scenery.begun = begun
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		look(WorldOrigin.to_world(camera.global_position), -camera.global_basis.z)
	if Combat.rounds.get_round_count() == 0:
		_awaited.clear()
	# Behind the darkness there is no time left over: whoever sits there waits.
	var until: int = 0 if land.is_covered else land.frame_deadline
	while not is_done() or not _begun.is_empty():
		if Time.get_ticks_usec() >= maxi(until, began + roundi(_least_time() * 1000.0)):
			return
		if is_done():
			# Whoever that was for has gone, but see _end_work().
			_go_on_with(_begun.keys()[0])
		else:
			step()


## `own` is where this peer's own player is now, or INF, and `others` where the
## others are (canonical). Whenever one has entered another chunk, or came or
## left, it works out anew what is missing, and lets the plan forget what nobody
## is near any more.
func follow(
	plan: SceneryPlan, own: Vector3, others: PackedVector3Array, streaming: GroundStreaming
) -> void:
	var own_in: Array[Vector2i] = ChunkReach.chunks_of([own] if own.is_finite() else [])
	var others_in: Array[Vector2i] = ChunkReach.chunks_of(others)
	var is_judge: bool = NetManager.is_host()
	var others_within: float = streaming.planned_distance if is_judge else streaming.planned_for_guest
	if (
		plan == _plan and streaming == _streaming and own_in == _own_in
		and others_in == _others_in and others_within == _others_within
	):
		return
	if plan != _plan:
		_end_work()
	if streaming != _streaming:
		_streaming = streaming
		_offsets = ChunkReach.offsets_within(streaming.planned_distance)
	_plan = plan
	_own_in = own_in
	_others_in = others_in
	_others_within = others_within
	_find_missing()


func _find_missing() -> void:
	_wanted.clear()
	_missing.clear()
	_next = NONE
	if _plan == null:
		return
	var kept: Dictionary[Vector2i, SceneryCell] = {}
	for offset: Vector2i in _offsets:
		for middle: Vector2i in _others_in if ChunkReach.is_within(offset, _others_within) else []:
			_want(middle + offset, true, kept)
		for middle: Vector2i in _own_in:
			_want(middle + offset, false, kept)
	_plan.kept = kept


func _want(coord: Vector2i, for_others: bool, kept: Dictionary[Vector2i, SceneryCell]) -> void:
	if _wanted.has(coord) or _plan.is_bare(coord):
		if for_others and _wanted.has(coord):
			_wanted[coord] = true
		return
	_wanted[coord] = for_others
	if _plan.has_cell(coord):
		kept[coord] = _plan.cell(coord)
	else:
		_missing.append(coord)


## This peer's own player looks from `from` (canonical) along `toward`.
func look(from: Vector3, toward: Vector3) -> void:
	_eye = Vector2(from.x, from.z)
	var now: Vector2 = Vector2(toward.x, toward.z).normalized()
	if now.dot(_toward) < SAME_WAY:
		_toward = now
		_next = NONE


## Does one small piece of the work. Returns whether there is more.
func step() -> bool:
	if not _awaited.is_empty():
		if _go_on_with(_awaited[0]):
			_awaited.pop_front()
	elif not _missing.is_empty():
		if _next == NONE:
			_next = _choose()
		if _go_on_with(_missing[_next]):
			_missing.remove_at(_next)
			_next = NONE
	return not is_done()


## Whether everything is known that was asked for last.
func is_done() -> bool:
	return _awaited.is_empty() and _missing.is_empty()


## The work on chunk `coord` that has been begun here, or null.
func begun(coord: Vector2i) -> SceneryJob:
	return _begun.get(coord)


## Does a small piece of planning `coord`. Returns whether that was the last.
func _go_on_with(coord: Vector2i) -> bool:
	if not _begun.has(coord):
		_begun[coord] = _plan.plan_cell(coord)
	if not _begun[coord].step():
		return false
	if _wanted.has(coord):
		_plan.kept[coord] = _begun[coord].get_cell()
	_begun.erase(coord)
	return true


## Nothing that has been begun is wanted any more. It is a chunk or two, and is
## done to the end: a place that is half put together (KitPlace) holds on to
## itself, and would stay in memory for good.
func _end_work() -> void:
	for job: SceneryJob in _begun.values():
		job.finish()
	_begun.clear()
	_awaited.clear()


## What the next piece of work gets however busy the frame is, ms.
func _least_time() -> float:
	if not _awaited.is_empty():
		return _streaming.planned_hurry
	if _missing.is_empty():
		return 0.0
	if _next == NONE:
		_next = _choose()
	return _streaming.planned_budget if _is_pressing else 0.0


## Which of the missing chunks to plan next: the nearest of those the player
## looks at, then the nearest to any of the others, then the nearest.
func _choose() -> int:
	var for_others: int = NONE
	_is_pressing = true
	for index: int in _missing.size():
		if _is_looked_at(_missing[index]):
			return index
		if for_others == NONE and _wanted[_missing[index]]:
			for_others = index
	_is_pressing = for_others != NONE
	return maxi(for_others, 0)


func _is_looked_at(coord: Vector2i) -> bool:
	var off: Vector2 = SceneryPlan.chunk_area(coord).get_center() - _eye
	var ahead: float = off.dot(_toward)
	var beside: float = absf(off.cross(_toward)) - TerrainSettings.CHUNK_SIZE * 0.5
	return ahead > 0.0 and beside < ahead * _streaming.planned_first_slope


## What is still unknown on the way of a round goes before all else. Every peer
## knows its whole way the moment it leaves the barrel.
func _on_round_launched(shot: Shot, _owned: bool) -> void:
	var far: FarScenery = WorldRay.far_scenery
	if far == null or _plan == null or ChunkManager.active != get_parent():
		return
	var flight: Ballistics = Ballistics.new(shot.direction, shot.weapon)
	var way: PackedVector3Array = flight.path_between(0.0, flight.get_end_time())
	for index: int in range(1, way.size()):
		var from: Vector3 = shot.origin + way[index - 1]
		if from.y < _plan.ground.height_at(from.x, from.z):
			return
		for coord: Vector2i in far.unknown_on(from, shot.origin + way[index]):
			if not _awaited.has(coord):
				_awaited.append(coord)
