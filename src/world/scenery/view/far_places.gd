class_name FarPlaces
extends Node3D
## The plain meshes of all places that are far off, those of one large square
## of the land in one draw: from a hill there are eighty of them in sight, of
## two hundred triangles each. A place the eye comes near to is taken out again
## well before its full mesh takes over, and is drawn by its own PlaceView
## until it is far off once more.
##
## In a square that is all very far off each is only its outline (FarOutline).
##
## A square is joined as soon as every place there is known to be in it stands: a
## hundred of them on their own while the others are made would be more draws than
## a view may have. For the same reason one that is not near and has nothing to be
## seen yet comes up out of the ground as a whole. That is done a little at a time,
## and once more whenever another place turns up; what the square was drawn as
## stays until then, so that nothing is missing or there twice for as much as a
## frame.

## Side of a square, m. Larger ones are fewer draws, but more of each is drawn
## for nothing where only a corner of it is in sight.
const SIDE: float = 480.0

var _settings: SceneryViewSettings
var _in_browser: bool
var _drawn: Dictionary[Vector2i, MeshInstance3D] = {}
## The places that are in the mesh of each square, and those that should be.
var _joined: Dictionary[Vector2i, Array] = {}
var _wanted: Dictionary[Vector2i, Array] = {}
## Whether what is drawn of a square is only the outline of its places, and
## whether it should be.
var _coarse: Dictionary[Vector2i, bool] = {}
var _is_far: Dictionary[Vector2i, bool] = {}
## Squares whose mesh is not what it should be.
var _due: Array[Vector2i] = []
var _has_looked: bool = false
## How many more places stand since then: a few can wait.
var _news: int = 0
## Those that are still coming up, and how much of the way they have come, 0 to 1.
var _rising: Dictionary[Vector2i, float] = {}
## Lets a place come up on its own, and tells whether all of a square so far from
## an eye have been found (PlaceFinder.is_square_known).
var _let_rise: Callable
var _is_found: Callable
## Whether a square is left as it is until all of it stands (PlaceView.rise), and
## those that are only because there may be more in them.
var _is_waiting: bool = false
var _unfound: Array[Vector2i] = []
## What the first of them is being made of.
var _surface: Array = []
var _next: int = 0


func _init(
	settings: SceneryViewSettings, in_browser: bool, let_rise: Callable, is_found: Callable
) -> void:
	_let_rise = let_rise
	_is_found = is_found
	_settings = settings
	_in_browser = in_browser


## The eye has moved on.
func look_again() -> void:
	_has_looked = false


## The plain mesh of another place stands.
func tell_of_another() -> void:
	_news += 1


## Whether there is anything to be seen of `square`.
func is_drawn(square: Vector2i) -> bool:
	return _joined.has(square)


## Lets those that were not there when the world was shown come up for `delta` s
## more. `is_hidden`: nobody sees any of it, and all may stand.
func grow(delta: float, is_hidden: bool) -> void:
	for square: Vector2i in _rising.keys():
		_rise(square, 1.0 if is_hidden else _rising[square] + delta / _settings.rise_seconds)


## Does one small piece of the work for the places `known`, whose `away` has to
## be up to date for an eye at `eye`. Returns whether there was any. `for_few`:
## though only a few more places stand than when it was done last, or none does and
## a square is known whole now.
func step(known: Dictionary[Vector3i, PlaceView], eye: Vector2, for_few: bool) -> bool:
	var asks: int = 1 if for_few else _settings.join_at_once
	if not _has_looked or _due.is_empty() and (
		_news >= asks or for_few and _is_another_found(eye)
	):
		_has_looked = true
		_news = 0
		_look_round(known, eye)
		return true
	if _due.is_empty():
		return false
	var square: Vector2i = _due[0]
	var views: Array = _wanted.get(square, [])
	if _surface.is_empty():
		_next = 0
		_surface = FarJoin.empty_surface()
	if _next < views.size():
		var view: PlaceView = views[_next]
		_next += 1
		var corner: Vector2 = Vector2(square) * SIDE
		var off: Vector3 = Vector3(-corner.x, 0.0, -corner.y)
		FarJoin.append(_surface, view.far_surface(_is_far[square]), view.frame.origin + off)
		return true
	_show(square, views)
	_due.pop_front()
	_surface = []
	return true


## A place that is let go of, or has become another one.
func forget(view: PlaceView) -> void:
	view.is_drawn_with_others = false
	for square: Vector2i in _joined:
		if _joined[square].has(view):
			_put_out(square)
			return


func clear() -> void:
	for square: Vector2i in _joined.keys():
		_put_out(square)
	_wanted.clear()
	_unfound.clear()
	_due.clear()
	_surface = []
	_has_looked = false
	_news = 0


## How near `square` comes to `eye`, m.
static func nearest(square: Vector2i, eye: Vector2) -> float:
	return RoundTheEye.nearest(Rect2(Vector2(square) * SIDE, Vector2.ONE * SIDE), eye)


func is_done() -> bool:
	return (
		_has_looked and _news == 0 and _due.is_empty() and _rising.is_empty()
		and not _is_waiting
	)


func _look_round(known: Dictionary[Vector3i, PlaceView], eye: Vector2) -> void:
	var from: float = _settings.near_reach(false, _in_browser) + _settings.join_ahead
	# A little further than one alone would be drawn: it is looked at only now
	# and then.
	var to: float = _settings.far_to + _settings.look_for_places_every
	_wanted.clear()
	_is_far.clear()
	_unfound.clear()
	var held: Dictionary[Vector2i, bool] = {}
	for view: PlaceView in known.values():
		if view.is_small or view.away <= from or view.away >= to:
			continue
		var square: Vector2i = view.square
		if view.is_far_there() and (view.risen >= 1.0 or view.is_waiting):
			_wanted.get_or_add(square, []).append(view)
		# What is further off than it is drawn may never be made.
		elif view.is_far_there() or view.away < _settings.far_to:
			held[square] = true
	for square: Vector2i in _wanted:
		if not held.has(square) and not _is_all_found(square, eye):
			_unfound.append(square)
			held[square] = true
		elif not held.has(square) and _is_seen_in_part(square):
			held[square] = true
	_is_waiting = not held.is_empty()
	for square: Vector2i in held:
		# As it is, but for those the eye has come near to.
		var stay: Array = _joined.get(square, []).filter(
			func(view: PlaceView) -> bool: return view.away > from and view.away < to
		)
		if stay.is_empty():
			_wanted.erase(square)
		else:
			_wanted[square] = stay
	_due.clear()
	_surface = []
	for square: Vector2i in _wanted:
		_is_far[square] = nearest(square, eye) > _settings.coarse_from
		if _joined.get(square) != _wanted[square] or _coarse[square] != _is_far[square]:
			_due.append(square)
	for square: Vector2i in _joined:
		if not _wanted.has(square):
			_due.append(square)


## Whether nothing more is to be found in `square` that waits to be seen with it.
func _is_all_found(square: Vector2i, eye: Vector2) -> bool:
	return is_drawn(square) or _is_found.call(eye, nearest(square, eye))


## Whether one that was left because there might be more in it is known whole now.
func _is_another_found(eye: Vector2) -> bool:
	return _unfound.any(func(square: Vector2i) -> bool: return _is_all_found(square, eye))


## Whether some of the places of `square` are to be seen while others wait. Then
## those come up on their own.
func _is_seen_in_part(square: Vector2i) -> bool:
	var waiting: Array = _wanted[square].filter(
		func(view: PlaceView) -> bool: return view.is_waiting
	)
	if waiting.is_empty() or waiting.size() == _wanted[square].size() and not is_drawn(square):
		return false
	for view: PlaceView in waiting:
		_let_rise.call(view)
	return true


func _show(square: Vector2i, views: Array) -> void:
	var risen: float = _rising.get(square, 1.0)
	_put_out(square)
	if views.is_empty():
		return
	var figure: MeshInstance3D = MeshInstance3D.new()
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	figure.layers = SceneryViewSettings.RENDER_LAYER
	figure.position = Vector3(square.x, 0.0, square.y) * SIDE
	figure.mesh = FarJoin.mesh_of(_surface)
	_drawn[square] = figure
	add_child(figure)
	_joined[square] = views
	_coarse[square] = _is_far[square]
	for view: PlaceView in views:
		view.is_drawn_with_others = true
		if view.is_waiting:
			risen = 0.0
			view.is_waiting = false
			view.rise(1.0)
	_rise(square, risen)


## Has the mesh of `square` out of the ground by `share` of the way: at none of it
## the top of its highest place is where its foot will be.
func _rise(square: Vector2i, share: float) -> void:
	var under: float = 0.0
	if share < 1.0:
		_rising[square] = share
		for view: PlaceView in _joined[square]:
			under = maxf(under, view.height())
	else:
		_rising.erase(square)
	_drawn[square].position.y = -under * (1.0 - smoothstep(0.0, 1.0, share))


## Every place of the square is on its own again.
func _put_out(square: Vector2i) -> void:
	if not _joined.has(square):
		return
	for view: PlaceView in _joined[square]:
		view.is_drawn_with_others = false
	_joined.erase(square)
	_rising.erase(square)
	_coarse.erase(square)
	_drawn[square].free()
	_drawn.erase(square)
