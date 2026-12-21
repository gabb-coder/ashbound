class_name PlayerTrails
extends RefCounted
## Host only: where each player reported standing, keyed by when they sent
## it. Lets the host check a claim's origin against where the shooter was at
## the claim's fire time rather than where they are now.
##
## Stamps are each client's own `sent_at`, seconds on that client's session
## clock: the clock its fire times are on too. Positions are canonical feet
## positions (WorldOrigin.to_world). Pure: holds no scene references.

## Keys of the Dictionary `sample` returns.
const COVERAGE: StringName = &"coverage"
const FEET: StringName = &"feet"
const HEIGHT: StringName = &"height"

## One point (the feet) per entry; its radius slot holds the collider height.
const CHANNELS: int = 1

var _capacity: int
## A state this much older than a trail's newest entry starts it again, s.
var _restart_seconds: float
var _trails: Dictionary[int, PositionHistory] = {}
var _points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
var _heights: PackedFloat32Array = PackedFloat32Array([0.0])


## `capacity` is the most entries kept per player. A state stamped more than
## `restart_seconds` before a player's newest entry starts their trail again.
func _init(capacity: int, restart_seconds: float = INF) -> void:
	_capacity = maxi(capacity, 1)
	_restart_seconds = restart_seconds


## Adds where `peer_id` stood at `sent_at`: `feet` canonical, `height` the
## collider height in metres. Returns false, storing nothing, when `sent_at`
## is not newer than that player's newest entry (it came out of order). More
## than restart_seconds older, the player's clock stepped back (it synced
## after they started sending), and their trail starts again from it.
func record(peer_id: int, sent_at: float, feet: Vector3, height: float) -> bool:
	var trail: PositionHistory = _trails.get(peer_id)
	if trail != null and sent_at < trail.newest_time() - _restart_seconds:
		trail.clear()
	if trail == null:
		trail = PositionHistory.new(CHANNELS, _capacity)
		_trails[peer_id] = trail
	_points[0] = feet
	_heights[0] = height
	return trail.record(sent_at, _points, _heights)


## Where `peer_id` stood at `time`, as `{coverage, feet, height}`: coverage a
## PositionHistory.Coverage, feet canonical, height in metres. EMPTY, with
## zero feet and height, for a player with no trail.
func sample(peer_id: int, time: float) -> Dictionary:
	var trail: PositionHistory = _trails.get(peer_id)
	var points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
	var heights: PackedFloat32Array = PackedFloat32Array([0.0])
	var coverage: PositionHistory.Coverage = PositionHistory.Coverage.EMPTY
	if trail != null:
		coverage = trail.sample(time, points, heights)
	return {COVERAGE: coverage, FEET: points[0], HEIGHT: heights[0]}


## The newest `sent_at` held for `peer_id`, s; NAN when there is none.
func newest_time(peer_id: int) -> float:
	var trail: PositionHistory = _trails.get(peer_id)
	return trail.newest_time() if trail != null else NAN


func forget(peer_id: int) -> void:
	_trails.erase(peer_id)


func clear() -> void:
	_trails.clear()
