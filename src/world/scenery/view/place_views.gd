class_name PlaceViews
extends Node3D
## The places of the open land round the eye, each as a PlaceView: found by a
## PlaceFinder, joined in full a while before the eye comes near and as a
## plain mesh out to where the skyline takes over. The nearest come first.

var _settings: SceneryViewSettings
var _in_browser: bool
var _finder: PlaceFinder
var _known: Dictionary[Vector3i, PlaceView] = {}
var _spare: Array[PlaceView] = []
var _wanted: PlacesWanted
## Those that are still coming up where somebody may see it.
var _rising: Array[PlaceView] = []
var _is_hidden: bool = false
var _eye: Vector2 = Vector2.INF
## Whose turn it is of joining, finding, plain and full.
var _next: int = 0
## Those far off, joined square by square.
var _joined: FarPlaces


func _init(settings: SceneryViewSettings, in_browser: bool, plan_chunk: Callable) -> void:
	_settings = settings
	_in_browser = in_browser
	_wanted = PlacesWanted.new(settings)
	_finder = PlaceFinder.new(settings, in_browser, plan_chunk, _take, _is_known)
	_joined = FarPlaces.new(settings, in_browser, _let_rise, _finder.is_square_known)
	add_child(_joined)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for view: PlaceView in _spare:
			view.free()


## Another world, or the first.
func start_over(plan: SceneryPlan) -> void:
	_joined.clear()
	for key: Vector3i in _known.keys():
		_let_go(key)
	_wanted.clear()
	_eye = Vector2.INF
	_finder.start_over(plan)


## Does one small piece of the work for an eye at `eye` (canonical x and z) and
## for the places nearer than `within` m. Returns whether there was any. Beyond
## `first_sight` finding places, plain meshes and full ones take turns: the
## hills are not empty for long after a leap, and whoever runs towards a place
## still finds it whole. Joining those far off is one more turn.
func step(eye: Vector2, within: float = INF) -> bool:
	if _look_round(eye) or _finder.step_small(_eye, within) or _finder.step_fixed(within):
		return true
	if within <= _settings.first_sight():
		return _finder.step_large(_eye, within) or _step_near(within)
	return _step_by_turns([_join, _find_large, _step_far, _step_near], within) or _join_all(within)


## The same for what shows from afar alone: the plain meshes of the places.
func step_plain(eye: Vector2, within: float) -> bool:
	return (
		_look_round(eye) or _finder.step_fixed(within)
		or _step_by_turns([_join, _find_large, _step_far], within) or _join_all(within)
	)


func _step_by_turns(works: Array[Callable], within: float) -> bool:
	for turn: int in works.size():
		_next = (_next + 1) % works.size()
		if works[_next].call(within):
			return true
	return false


func _join(within: float) -> bool:
	return within >= _settings.by_square_from() and _joined.step(_known, _eye, false)


func _join_all(within: float) -> bool:
	return within >= _settings.far_to and _joined.step(_known, _eye, true)


func _find_large(within: float) -> bool:
	return _finder.step_large(_eye, within)


func _step_far(within: float) -> bool:
	if not _wanted.is_far(within):
		return false
	var view: PlaceView = _wanted.far[0]
	view.step_far()
	if view.wants_far():
		return true
	_wanted.far.pop_front()
	if _is_hidden or view.away <= _settings.first_sight() or view.away >= _settings.far_to:
		_joined.tell_of_another()
	elif view.away > _settings.by_square_from() and not _joined.is_drawn(view.square):
		view.rise(0.0)
		view.is_waiting = true
		_joined.tell_of_another()
	else:
		_let_rise(view)
	return true


func _let_rise(view: PlaceView) -> void:
	view.is_waiting = false
	view.rise(0.0)
	_rising.append(view)


func _step_near(within: float) -> bool:
	if not _wanted.is_near(within + _settings.place_reach):
		return false
	var view: PlaceView = _wanted.near[0]
	view.step_near()
	if not view.wants_near():
		# Its share of a mesh for many would stay where it stands in full now,
		# until somebody has the time to join the others without it.
		if view.is_drawn_with_others:
			_joined.forget(view)
		_wanted.near.pop_front()
	return true


## Lets the plain meshes that were not there when the world was shown come up
## for `delta` s more. `is_hidden`: nobody sees any of it, and all may stand.
## Returns whether another of them stands now: then it can be joined.
func grow(delta: float, is_hidden: bool) -> bool:
	_is_hidden = is_hidden
	_joined.grow(delta, is_hidden)
	var stood: bool = false
	for index: int in range(_rising.size() - 1, -1, -1):
		var more: float = 1.0 if is_hidden else delta / _settings.rise_seconds
		if _rising[index].rise(_rising[index].risen + more):
			_rising.remove_at(index)
			_joined.tell_of_another()
			stood = true
	return stood


## Whether every place nearer than `within` m is drawn as it looks from `eye`.
func is_ready(eye: Vector2, within: float = INF) -> bool:
	if not (
		eye.distance_to(_eye) < _settings.look_for_places_every
		and _finder.is_done(_eye, within)
		and not _wanted.is_near(within + _settings.place_reach)
	):
		return false
	return within <= _settings.first_sight() or (
		not _wanted.is_far(within) and (within < _settings.far_to or _joined.is_done())
	)


## Whether one that should be seen in full nearer than `within` m is not.
func is_late(within: float) -> bool:
	return _wanted.is_near(within)


## Whether one is not drawn at all that should be seen from afar nearer than
## `within` m, or nobody knows yet.
func is_plain_late(within: float) -> bool:
	return _wanted.is_far(within) or not _finder.is_large_known(_eye, within)


func views() -> Array[PlaceView]:
	return _known.values()


func spare_count() -> int:
	return _spare.size()


## Returns whether the eye has come so far that there was anything to do.
func _look_round(eye: Vector2) -> bool:
	if eye.distance_to(_eye) < _settings.look_for_places_every:
		return false
	_eye = eye
	_joined.look_again()
	_wanted.clear()
	# There are hundreds of them, and what each of the two sizes is asked is
	# the same for all.
	var keep: float = _finder.keep_to(false)
	var keep_small: float = _finder.keep_to(true)
	var drop: float = _settings.near_reach(false, _in_browser) + _settings.keep_behind
	var drop_small: float = _settings.near_reach(true, _in_browser) + _settings.keep_behind
	for key: Vector3i in _known.keys():
		var view: PlaceView = _known[key]
		view.away = view.middle().distance_to(eye)
		if view.away > (keep_small if view.is_small else keep):
			_let_go(key)
			continue
		if view.away > (drop_small if view.is_small else drop):
			view.drop_near()
		if view.is_waiting and view.away <= _settings.by_square_from():
			_let_rise(view)
		_wanted.add(view, eye)
	_finder.look_round(eye)
	_wanted.put_in_order()
	return true


func _is_known(key: Vector3i) -> bool:
	return _known.has(key)


## As PlaceFinder hands them over.
func _take(pieces: Array[SceneryPiece], at: Transform3D, small: bool, share: float) -> void:
	var key: Vector3i = PlaceFinder.key_of(at)
	if _known.has(key):
		return
	var view: PlaceView = (
		PlaceView.new(_settings, _in_browser) if _spare.is_empty() else _spare.pop_back()
	)
	view.far_triangles = roundi(_settings.far_triangles * share)
	view.coarse_triangles = roundi(_settings.coarse_triangles * share)
	view.take(pieces, at, small)
	add_child(view)
	_known[key] = view
	view.away = view.middle().distance_to(_eye)
	_wanted.insert(view, _eye)


func _let_go(key: Vector3i) -> void:
	var view: PlaceView = _known[key]
	_known.erase(key)
	_rising.erase(view)
	_joined.forget(view)
	view.let_go()
	remove_child(view)
	_spare.append(view)
