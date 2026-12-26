class_name PlacesWanted
extends RefCounted
## The places something is still to be made of: their full meshes, and the plain
## ones they show from afar. Each time the eye has moved they are put in order
## anew.

## The next is the first.
var near: Array[PlaceView] = []
var far: Array[PlaceView] = []

## Between these two plain meshes are made square by square, m.
var _by_square_from: float
var _by_square_to: float


func _init(settings: SceneryViewSettings) -> void:
	_by_square_from = settings.by_square_from()
	_by_square_to = settings.far_to


func clear() -> void:
	near.clear()
	far.clear()


## To be put in order afterwards. `view.away` is up to date for `eye`.
func add(view: PlaceView, eye: Vector2) -> void:
	if view.wants_near():
		near.append(view)
	if view.wants_far():
		view.square_away = FarPlaces.nearest(view.square, eye)
		far.append(view)


func put_in_order() -> void:
	near.sort_custom(_is_closer)
	far.sort_custom(_is_sooner)


## One more, where it belongs.
func insert(view: PlaceView, eye: Vector2) -> void:
	view.square_away = FarPlaces.nearest(view.square, eye)
	if view.wants_near():
		near.insert(near.bsearch_custom(view, _is_closer), view)
	if view.wants_far():
		far.insert(far.bsearch_custom(view, _is_sooner), view)


## Whether a full mesh is wanted no further off than `within` m.
func is_near(within: float) -> bool:
	return not near.is_empty() and near[0].away <= within


## The same of the plain ones, which further off do not come by distance.
func is_far(within: float) -> bool:
	if not far.is_empty() and far[0].away <= within:
		return true
	return within > _by_square_from and far.any(
		func(view: PlaceView) -> bool: return view.away <= within
	)


static func _is_closer(a: PlaceView, b: PlaceView) -> bool:
	return a.away < b.away


## Near by the nearest, and further off one square after the other: none of it
## is seen until all of it is there (FarPlaces).
func _is_sooner(a: PlaceView, b: PlaceView) -> bool:
	if minf(a.away, b.away) <= _by_square_from or maxf(a.away, b.away) > _by_square_to:
		return a.away < b.away
	if a.square_away != b.square_away:
		return a.square_away < b.square_away
	return a.square < b.square if a.square != b.square else a.away < b.away
