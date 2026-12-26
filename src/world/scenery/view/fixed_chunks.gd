class_name FixedChunks
extends RefCounted
## The chunks in which something was put down by hand (SceneryLayout.fixed),
## and which of them still want asking for it. They are few, and lie anywhere
## up to the horizon: going through every chunk of the land for them would be
## thousands.
##
## All positions are canonical, x and z.

const CHUNK: Vector2 = Vector2.ONE * TerrainSettings.CHUNK_SIZE
const CORNERS: Array[Vector2] = [
	Vector2.ZERO, Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0),
]

## Each of them, and whether it was asked.
var _asked: Dictionary[Vector2i, bool] = {}
## Those that want asking, the nearest first.
var _missing: Array[Vector2i] = []
## How far the nearest of them is, m; INF where none is missing.
var _nearest: float = INF
var _away: Dictionary[Vector2i, float] = {}


func _init(layout: SceneryLayout) -> void:
	if layout == null or layout.fixed == null:
		return
	for entry: SceneryEntry in layout.fixed.entries:
		var reach: float = _radius(entry)
		for corner: Vector2 in CORNERS:
			_asked[TerrainSettings.chunk_at(
				entry.at.x + corner.x * reach, entry.at.z + corner.y * reach
			)] = false


## Finds out which are missing within `reach` m of `eye`. Those further off
## than `forgotten` m want asking again when the eye comes back.
func look_round(eye: Vector2, reach: float, forgotten: float) -> void:
	_missing.clear()
	for coord: Vector2i in _asked:
		_away[coord] = RoundTheEye.nearest(Rect2(Vector2(coord) * CHUNK, CHUNK), eye)
		if _away[coord] > forgotten:
			_asked[coord] = false
		elif _away[coord] <= reach and not _asked[coord]:
			_missing.append(coord)
	_missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _away[a] < _away[b])
	_see_nearest()


## Whether none is missing nearer than `within` m.
func is_done(within: float = INF) -> bool:
	return _missing.is_empty() or _nearest > within


## The nearest one that is missing.
func next() -> Vector2i:
	return _missing[0]


## next() has been asked.
func take_next() -> void:
	_asked[_missing.pop_front()] = true
	_see_nearest()


func _see_nearest() -> void:
	_nearest = INF if _missing.is_empty() else _away[_missing[0]]


## How far `entry` may reach from where it stands, m.
static func _radius(entry: SceneryEntry) -> float:
	if entry.building != null:
		return maxf(entry.building.footprint.length() * 0.5, SceneryRecipes.ANY_RADIUS)
	if SceneryRecipes.kinds().has(entry.kind):
		return SceneryRecipes.radius(entry.kind)
	return maxf(entry.size.length() * 0.5, SceneryRecipes.ANY_RADIUS)
