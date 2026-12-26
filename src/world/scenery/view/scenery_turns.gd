class_name SceneryTurns
extends RefCounted
## In what order the scenery round the eye is made. First all that is near:
## nobody is shown the world without it. Then what is large on the screen: the
## houses as plain meshes, those of the level too, trees, walls, rocks, pylons.
## Where the world has only just been shown that goes on however far off they
## are; whoever walks has those already, and wants the bushes and stones between
## them and the houses in full, which come after that. Then come the plain meshes
## of the places on the skyline, before the houses further off are furnished.
##
## What is near is never done with for whoever keeps running. So while nothing
## near is late the nearest of the large things have a share of that turn, and
## they are made a while ahead of where he would miss them.
##
## Within one turn the rings, the places and the lines have a piece done one
## after the other.

## Past the large things one piece in so many goes to the plain meshes of
## places as far off as there are any. Whoever keeps running never lets the
## nearer turns run out of work, and the hills before him would stay empty.
const FAR_SHARE: int = 4
const FAR_PLACES: int = 1 << 8
## The same of the turn for what is near, for large things a little further off:
## so many pieces of so many, one after the other, for whoever is asked for
## something else each time has to look round each time.
const LARGE_PIECES: int = 10
const OF_PIECES: int = 30
## The turn for the large things nearest by.
const FIRST_LARGE: int = 1

var _settings: SceneryViewSettings
var _rings: ScatterRings
var _places: PlaceViews
var _lines: LineViews
## Does a piece of what the level has of its own.
var _level: Callable
## How far each turn goes, m, and whether it is for what is large alone.
var _reaches: PackedFloat32Array = PackedFloat32Array()
var _is_large: Array[bool] = []
## Past which turn all that is large has been seen to, and whether it still
## comes before the rest.
var _last_large: int = 0
var _has_all_large: bool = false
## The turn for the places on the skyline, and whether that has been seen to.
var _skyline: int = 0
var _has_skyline: bool = false
## Whether something near is late, whether something large is that is no further
## than the nearest turn for those, and whether that turn has nothing to do.
var _is_near_late: bool = false
var _is_behind: bool = false
var _has_near_large: bool = false
## Modules nobody has asked the colour of yet.
var _modules: Array[StringName] = SceneryKit.modules().duplicate()
var _turn: int = 0
## Whose piece of work is next, and which of them have nothing left to do in
## this turn, a bit each, and FAR_PLACES.
var _next: int = 0
var _idle: int = 0
var _pieces_done: int = 0


func _init(
	settings: SceneryViewSettings, rings: ScatterRings, places: PlaceViews, lines: LineViews,
	level: Callable
) -> void:
	_settings = settings
	_rings = rings
	_places = places
	_lines = lines
	_level = level
	_add(settings.first_sight(), false)
	for reach: float in settings.large_turns:
		_add(reach, true)
	_last_large = _reaches.size() - 1
	for reach: float in settings.turns.slice(1):
		_add(reach, false)
		if _skyline == 0:
			_skyline = _reaches.size()
			_add(settings.far_to, true)
	_add(INF, false)


## The eye has moved, to `eye`: all of them once more. Those with nothing to do
## are through in no time.
func begin(eye: Vector2) -> void:
	_turn = 0
	_idle = 0
	_has_near_large = false
	var within: float = _reaches[FIRST_LARGE]
	_is_behind = _rings.is_late(eye, within, true) or _places.is_plain_late(within)


## Whether something is missing near by is for others to say, frame by frame.
func tell_near(is_late: bool) -> void:
	_is_near_late = is_late


## Somebody who had nothing left to do in this turn may have again.
func ask_again() -> void:
	_idle = 0


## The world is another one, or the eye was put down elsewhere.
func arrive() -> void:
	_has_all_large = false
	_has_skyline = false


## Nothing near is missing any more. What is still to be got ready there for a
## few steps later can wait for what is large.
func leave_near() -> void:
	if _turn == 0 and not _has_all_large:
		_turn = FIRST_LARGE
		_idle = 0


## Whether all that is large and nearer than the last of `large_turns` has been
## there since then.
func is_past_large() -> bool:
	return _has_all_large


## Whether something large is missing that anybody would see: since the world
## was shown, or because the eye moves faster than it is made.
func is_large_missing() -> bool:
	return not _has_skyline or _is_behind


## Does one small piece of the work for an eye at `eye`. Returns whether there
## is more.
func step(eye: Vector2) -> bool:
	if _step_turn(eye):
		return true
	_turn += 1
	_idle = 0
	_has_all_large = _has_all_large or _turn > _last_large
	if _has_all_large and _turn > FIRST_LARGE and _turn <= _last_large:
		_turn = _last_large + 1
	_has_skyline = _has_skyline or _turn > _skyline
	if _has_skyline and _turn == _skyline:
		_turn += 1
	if _turn < _reaches.size():
		return true
	_turn = _reaches.size() - 1
	return false


func _add(reach: float, is_large: bool) -> void:
	_reaches.append(reach)
	_is_large.append(is_large)


func _step_turn(eye: Vector2) -> bool:
	var within: float = _reaches[_turn]
	if _turn == _skyline:
		return _places.step_plain(eye, within)
	if _is_large[_turn]:
		if _step_large(eye, _ahead_of(within)):
			return true
		_is_behind = false
		return false
	# Whatever is still missing here would hold somebody up who walks up to it.
	if within == INF and not _modules.is_empty():
		var module: StringName = _modules.pop_back()
		if not FarLook.has_looked_at(module):
			FarLook.look_at(module)
		return true
	_pieces_done += 1
	if _turn == 0 and _step_share_of_large(eye):
		return true
	if _turn > 0 and is_past_large() and _pieces_done % FAR_SHARE == 0 and _idle & FAR_PLACES == 0:
		if _places.step(eye, _settings.far_to):
			return true
		_idle |= FAR_PLACES
	return _step_parts(
		[_rings.step, _places.step, _lines.step, _level], eye, within
	)


## Does a piece for what is large while there is still work near by, if it is its
## turn. Returns whether it did.
func _step_share_of_large(eye: Vector2) -> bool:
	if _is_near_late or _has_near_large or _pieces_done % OF_PIECES >= LARGE_PIECES:
		return false
	var idle: int = _idle
	_idle = 0
	_has_near_large = not _step_large(eye, _ahead_of(_reaches[FIRST_LARGE]))
	_idle = idle
	_is_behind = _is_behind and not _has_near_large
	return not _has_near_large


## How far the large things are made that should be there to `within` m: further
## for whoever has them all, so that he does not run after them.
func _ahead_of(within: float) -> float:
	return within + (_settings.large_ahead if _has_all_large else 0.0)


## The level's own come before all others: nothing has to be planned for them,
## and nothing else shows as much for as little work.
func _step_large(eye: Vector2, within: float) -> bool:
	return _level.call(eye, _settings.far_to) or _step_parts(
		[_rings.step.bind(true), _places.step_plain, _lines.step], eye, within
	)


func _step_parts(parts: Array[Callable], eye: Vector2, within: float) -> bool:
	for turn: int in parts.size():
		_next = (_next + 1) % parts.size()
		if _idle & (1 << _next) != 0:
			continue
		if parts[_next].call(eye, within):
			return true
		_idle |= 1 << _next
	return false
