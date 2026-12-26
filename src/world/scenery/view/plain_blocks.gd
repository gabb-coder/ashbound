class_name PlainBlocks
extends RefCounted
## The blocks of the places that belong to a level (SceneryPlace) of which
## nothing at all is drawn yet. Their plain meshes are large things like any
## house of the open land, so the SceneryView makes them in the same turn as
## those (SceneryTurns), whoever's they are. One that is done while somebody
## may be looking comes up out of the ground. Those near by come last: nobody is
## shown the world before their place has made them in full.

var _settings: SceneryViewSettings
## How far a block is from an eye at a canonical x and z, m.
var _away: Callable
var _bare: Array[PlaceView] = []
var _rising: Array[PlaceView] = []
## Where they were last put in order for, the nearest last.
var _eye: Vector2 = Vector2.INF


func _init(settings: SceneryViewSettings, away: Callable) -> void:
	_settings = settings
	_away = away


## What `pieces` cover of the ground, x and z.
static func area_of(pieces: Array[SceneryPiece]) -> Rect2:
	var area: Rect2 = Rect2(pieces[0].at.origin.x, pieces[0].at.origin.z, 0.0, 0.0)
	for piece: SceneryPiece in pieces:
		var foot: Vector2 = Vector2(piece.at.origin.x, piece.at.origin.z)
		var reach: Vector2 = Vector2.ONE * SceneryKit.radius(piece)
		area = area.merge(Rect2(foot - reach, reach * 2.0))
	return area


func add(block: PlaceView) -> void:
	_bare.append(block)
	_eye = Vector2.INF


## Does one small piece of the work for an eye at `eye` and what it sees nearer
## than `within` m. Returns whether there was any.
func step(eye: Vector2, within: float) -> bool:
	if within <= _settings.first_sight():
		return false
	if not eye.distance_to(_eye) < _settings.look_for_places_every:
		_eye = eye
		for block: PlaceView in _bare:
			block.away = _away.call(block, eye)
			if block.away <= _settings.first_sight():
				block.away = _settings.far_to
		_bare.sort_custom(func(a: PlaceView, b: PlaceView) -> bool: return a.away > b.away)
	# The place itself has been at work on them too.
	while not _bare.is_empty() and (_bare[-1].is_far_there() or _bare[-1].is_near_there()):
		_bare.pop_back()
	if _bare.is_empty() or _bare[-1].away > minf(within, _settings.far_to):
		return false
	_bare[-1].step_far()
	if _bare[-1].is_far_there():
		come_up(_bare.pop_back())
	return true


## `block` has its plain mesh now, and nobody was to see it come.
func come_up(block: PlaceView) -> void:
	var streamed: ChunkManager = ChunkManager.active
	if streamed == null or streamed.is_covered or block.is_near_there():
		return
	block.rise(0.0)
	_rising.append(block)


## Lets them come up for `delta` s more.
func grow(delta: float) -> void:
	for index: int in range(_rising.size() - 1, -1, -1):
		if _rising[index].rise(_rising[index].risen + delta / _settings.rise_seconds):
			_rising.remove_at(index)


func are_growing() -> bool:
	return not _rising.is_empty()
