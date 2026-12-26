extends SceneryViewCase
## Far places are drawn many at a time, each of them once, and never one that
## the eye is close to.

const FAST: float = 25.0
const PIECES_A_FRAME: int = 24
## After what is near the skyline stands in so many pieces of work, a tenth more
## than were counted, and before the houses further off are furnished. Some three
## thousand of them go into joining the squares again and again as their places
## come: or each would be a draw of its own until the last (test_draws_arriving).
const MOST_PIECES: int = 51300
## Of its height, what a square comes up by in one frame.
const MOST_AT_ONCE: float = 0.05

## How far each square was up a frame ago, 0 to 1, and which places waited then.
var _stood: Dictionary[Vector2i, float] = {}
var _waited: Dictionary[PlaceView, bool] = {}


func test_each_is_drawn_once_and_where_it_stands() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	var together: int = 0
	var alone: int = 0
	var triangles: int = 0
	var coarse: int = 0
	for place: PlaceView in view.places().views():
		if place.is_small:
			continue
		assert_eq(place._far.visible, not place.is_drawn_with_others)
		if place.is_drawn_with_others:
			together += 1
			var is_coarse: bool = _is_coarse(place)
			coarse += 1 if is_coarse else 0
			var drawn: Array = place.far_surface(is_coarse)
			triangles += drawn[Mesh.ARRAY_INDEX].size() / 3
			if is_coarse:
				assert_gt(place.away, view.settings.coarse_from, "only its outline")
			else:
				assert_eq(drawn[Mesh.ARRAY_INDEX].size() / 3, ScatterSheet.triangles_of(place._far.mesh))
			_assert_is_in_a_square(place)
		elif place._far.mesh != null and place.away < view.settings.far_to:
			alone += 1
			assert_lte(place.away, _close())
	var draws: int = 0
	for figure: MeshInstance3D in _squares():
		draws += 1
		triangles -= ScatterSheet.triangles_of(figure.mesh)
	assert_eq(triangles, 0, "all of them and nothing else")
	gut.p("%d places in %d draws, %d of them coarse, %d alone" % [together, draws, coarse, alone])
	assert_between(coarse, 1, together - 1)
	assert_gt(together, draws * 3)


## Nobody waits unseen for a square that never gets whole, and a square comes out
## of the ground bit by bit.
func test_what_waits_for_its_square_comes_up_with_it() -> void:
	make_view(true)
	var at: Vector3 = on_ground(FAR)
	look_from(at)
	give_no_time()
	view._process(TICK)
	var waited: Dictionary[PlaceView, bool] = {}
	var most: float = 0.0
	var pieces: int = 0
	while not view.places().is_ready(view._eye) and pieces < 2 * MOST_PIECES:
		view._process(TICK)
		pieces += 1
		for place: PlaceView in view.places().views():
			if place.is_waiting:
				waited[place] = true
				if place._far.visible or place.away <= view.settings.by_square_from():
					fail_test("%.0f m off, seen: %s" % [place.away, place._far.visible])
					return
		most = maxf(most, _highest_step())
	gut.p("%d waited, %.3f of the height in a frame" % [waited.size(), most])
	assert_gt(waited.size(), 0)
	assert_between(most, 0.001, MOST_AT_ONCE)
	for place: PlaceView in waited:
		assert_false(place.is_waiting)
		assert_true(place.is_drawn_with_others or place._far.visible)


## A square that waited for nothing but to be known whole is looked at again as
## soon as it is, though the eye stays where it is and no other place stands.
func test_a_square_is_not_forgotten_once_all_of_it_is_found() -> void:
	var settings: SceneryViewSettings = SceneryViewSettings.new()
	var found: Array[bool] = [false]
	var squares: FarPlaces = _squares_that(func(_eye: Vector2, _away: float) -> bool: return found[0])
	var place: PlaceView = _waiting_house(settings.by_square_from() + 100.0)
	var known: Dictionary[Vector3i, PlaceView] = {Vector3i.ZERO: place}
	assert_true(squares.step(known, Vector2.ZERO, true), "it looks round")
	assert_false(squares.step(known, Vector2.ZERO, true), "there may be more in it")
	assert_false(squares.is_drawn(place.square))
	assert_false(squares.is_done())
	found[0] = true
	var steps: int = 0
	while squares.step(known, Vector2.ZERO, true) and steps < MOST_PIECES:
		steps += 1
	assert_true(squares.is_drawn(place.square))
	assert_lt(steps, 10, "and it does not look for ever")
	assert_false(place.is_waiting)
	squares.grow(settings.rise_seconds, false)
	assert_true(squares.is_done())


## Whoever runs towards a square that is still coming up has it joined anew, now
## with more of each place: it goes on from where it was.
func test_a_square_joined_anew_goes_on_coming_up() -> void:
	var settings: SceneryViewSettings = SceneryViewSettings.new()
	var squares: FarPlaces = _squares_that(func(_eye: Vector2, _away: float) -> bool: return true)
	var place: PlaceView = _waiting_house(FarPlaces.SIDE * 2.0 + 10.0)
	var known: Dictionary[Vector3i, PlaceView] = {Vector3i.ZERO: place}
	while squares.step(known, Vector2.ZERO, true):
		pass
	squares.grow(settings.rise_seconds * 0.5, false)
	assert_true(squares._coarse[place.square])
	var stands: float = squares._drawn[place.square].position.y
	assert_lt(stands, 0.0, "half of it is still in the ground")
	var eye: Vector2 = Vector2(FarPlaces.SIDE * 2.0 - settings.coarse_from + 10.0, 0.0)
	place.away = place.middle().distance_to(eye)
	squares.look_again()
	while squares.step(known, eye, true):
		pass
	assert_false(squares._coarse[place.square], "it is another mesh now")
	assert_eq(squares._drawn[place.square].position.y, stands)
	squares.grow(settings.rise_seconds, false)
	assert_eq(squares._drawn[place.square].position.y, 0.0)


func test_the_skyline_comes_before_the_rest() -> void:
	make_view(true)
	fill(RULES.layout_of(false, SEED))
	var at: Vector3 = on_ground(Vector2i.ZERO)
	look_from(at)
	give_no_time()
	view._process(TICK)
	while not view.is_made_round(at):
		view._process(TICK)
	var pieces: int = 0
	# The outermost are found with the next search.
	var far_to: float = view.settings.far_to - view.settings.look_for_places_every
	while view.places().is_plain_late(far_to) and pieces < MOST_PIECES:
		view._process(TICK)
		pieces += 1
	gut.p("the skyline after %d pieces" % pieces)
	assert_between(pieces, 1, MOST_PIECES - 1)
	assert_false(view.is_made_round(at, view.settings.far_to), "the rest comes later")


func test_one_that_comes_near_is_on_its_own_in_time() -> void:
	make_view()
	var at: Vector3 = on_ground(FAR)
	look_from(at)
	draw_all()
	give_no_time()
	var near_to: float = view.settings.near_reach(false, false)
	for frame: int in 900:
		at.x += FAST * TICK
		look_from(at)
		for piece: int in PIECES_A_FRAME:
			view._process(TICK)
		for place: PlaceView in view.places().views():
			if place.is_drawn_with_others:
				var away: float = place.middle().distance_to(Vector2(at.x, at.z))
				if away < near_to:
					fail_test("frame %d: joined at %.0f m" % [frame, away])
					return
	pass_test("none")


func test_another_world_leaves_none_of_the_old_ones() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	assert_gt(_squares().size(), 0)
	GameState.ground_seed = SEED + 1
	fill()
	view._process(TICK)
	assert_eq(_squares().size(), 0)


func _squares_that(are_found: Callable) -> FarPlaces:
	return add_child_autofree(FarPlaces.new(
		SceneryViewSettings.new(), false, Callable(), are_found
	))


## A house whose plain mesh waits for its square, `away` m from the origin.
func _waiting_house(away: float) -> PlaceView:
	var place: PlaceView = autofree(PlaceView.new(SceneryViewSettings.new(), false))
	place.take(
		SceneryRecipes.make(&"house", SEED, false),
		Transform3D(Basis.IDENTITY, Vector3(away, 0.0, 0.0)), false
	)
	place.away = away
	while place.wants_far():
		place.step_far()
	place.is_waiting = true
	return place


## By how much of its height any square has come up since the last frame. One that
## was not drawn then was not there at all if any of its places waited for it;
## otherwise all of them were to be seen without it, and it is left out.
func _highest_step() -> float:
	var most: float = 0.0
	var joined: FarPlaces = view.places()._joined
	var stands: Dictionary[Vector2i, float] = {}
	for square: Vector2i in joined._drawn:
		var tall: float = 0.0
		var was: float = 1.0
		for place: PlaceView in joined._joined[square]:
			tall = maxf(tall, place.height())
			was = 0.0 if _waited.has(place) else was
		stands[square] = 1.0 + joined._drawn[square].position.y / tall
		most = maxf(most, stands[square] - _stood.get(square, was))
	_stood = stands
	_waited.clear()
	for place: PlaceView in view.places().views():
		if place.is_waiting:
			_waited[place] = true
	return most


## Whether the square it is drawn with shows only the outline of each.
func _is_coarse(place: PlaceView) -> bool:
	return view.places()._joined._coarse[Vector2i((place.middle() / FarPlaces.SIDE).floor())]


func _close() -> float:
	return view.settings.near_reach(false, false) + view.settings.join_ahead


func _squares() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	found.assign(view.places()._joined.get_children().filter(
		func(node: Node) -> bool: return not node.is_queued_for_deletion()
	))
	return found


func _assert_is_in_a_square(place: PlaceView) -> void:
	var drawn: Array = place.far_surface(_is_coarse(place))
	var first: Vector3 = place.frame.origin + drawn[Mesh.ARRAY_VERTEX][0]
	for figure: MeshInstance3D in _squares():
		if figure.mesh.get_aabb().grow(0.05).has_point(first - figure.position):
			var points: PackedVector3Array = figure.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for point: Vector3 in points:
				if point.distance_to(first - figure.position) < 0.01:
					return
	fail_test("%s is not where it should be" % place.frame.origin)
