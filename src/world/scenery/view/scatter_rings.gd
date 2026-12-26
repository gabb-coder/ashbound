class_name ScatterRings
extends Node3D
## All that stands and lies about in the open, drawn: a ScatterRing for every
## figure and state of detail, filled from lists that are worked out round the
## eye. The lists of a ring are made just before the ring, the closest rings
## first, so that what is near is there long before the woods on the horizon.

## The squares the lists are made for are chunks.
const CHUNK: float = TerrainSettings.CHUNK_SIZE

var _settings: SceneryViewSettings
var _in_browser: bool
var _plan: SceneryPlan
## Of each layer of the scatter.
var _lists: Dictionary[StringName, RoundTheEye] = {}
## The closest first.
var _rings: Array[ScatterRing] = []
## What a browser draws of a figure, where that is not all of it.
var _shares: Dictionary[StringName, float] = {}
## The layers of chunks that are being strewn, x and y the chunk and z the
## layer's place in ScatterKit.layers().
var _strewing: Dictionary[Vector3i, ScatterJob] = {}
## The chunks that are being planned.
var _jobs: Dictionary[Vector2i, SceneryJob] = {}
## What step() was asked last, z how far, and whether for what is large alone.
var _asked: Vector3 = Vector3.INF
var _asked_large: bool = false
## Those that had whole lists then and only want gathering, the most urgent last;
## and how many of all rings, and of their lists for a little later, need no more
## for that: there are many, and a step is short.
var _whole: Array[ScatterRing] = []
var _drawn: int = 0
## Those in which something is coming up.
var _growing: Array[ScatterRing] = []
var _listed: int = 0


func _init(settings: SceneryViewSettings, in_browser: bool) -> void:
	_settings = settings
	_in_browser = in_browser


## Draws `figures`, which all look like `look`, from now on.
func add_figures(figures: Array[StringName], look: ScatterLook) -> void:
	var layer: StringName = ScatterKit.layer_of(figures[0])
	if not _lists.has(layer):
		_lists[layer] = RoundTheEye.new(CHUNK, _list_layer.bind(layer))
	var near_to: float = look.draw_to
	if look.mid != null:
		near_to = look.mid_from
	elif look.far != null:
		near_to = look.far_from
	_add_level(layer, figures, look, look.near, Vector2(0.0, near_to))
	if look.mid != null:
		var mid_to: float = look.far_from if look.far != null else look.draw_to
		_add_level(layer, figures, look, look.mid, Vector2(look.mid_from, mid_to))
	if look.far != null:
		var far_to: float = look.afar_from if look.afar != null else _far_end(look)
		_add_level(layer, figures, look, look.far, Vector2(look.far_from, far_to))
	if look.afar != null:
		_add_level(layer, figures, look, look.afar, Vector2(look.afar_from, _far_end(look)))
	if look.proxy != null and look.shadow_to > 0.0:
		var plain_from: float = look.shadow_to
		if look.afar != null and look.shadow_afar_from < look.shadow_to:
			plain_from = look.shadow_afar_from
			_add_level(layer, figures, look, look.afar, Vector2(plain_from, look.shadow_to), true)
		_add_level(layer, figures, look, look.proxy, Vector2(0.0, plain_from), true)


## Draws one more ring, whose `lists` somebody else has filled.
func add_ring(ring: ScatterRing) -> void:
	_rings.append(ring)
	_rings.sort_custom(func(a: ScatterRing, b: ScatterRing) -> bool: return a.to < b.to)
	var ahead: float = _settings.list_ahead + _settings.search_every
	ring.lists.reach = maxf(ring.lists.reach, ring.reach() + ahead)
	_asked = Vector3.INF
	add_child(ring)


## Another world, or the first: nothing drawn is right any more.
func start_over(plan: SceneryPlan) -> void:
	_plan = plan
	_asked = Vector3.INF
	_jobs.clear()
	_strewing.clear()
	_growing.clear()
	for ring: ScatterRing in _rings:
		ring.forget()
		ring.lists.forget()
	for lists: RoundTheEye in _lists.values():
		lists.forget()
	_shares.clear()
	for rule: SceneryScatterRule in plan.rules.scatter if plan.rules != null else []:
		if _in_browser and rule.in_browser < 1.0:
			for figure: StringName in rule.figures:
				_shares[figure] = rule.in_browser


## Does one small piece of the work for an eye at `eye` (canonical x and z) and
## for what it sees nearer than `within` m. Returns whether there was any. Rings
## whose lists are whole come first, for those are soon gathered and would else
## wait for the lists of others; then the closest ones, then what is worked out
## ahead for them. With `only_large` it is only what shows from afar, and nothing
## ahead; the ropeways first, which reach the furthest and are soon made.
func step(eye: Vector2, within: float = INF, only_large: bool = false) -> bool:
	if _asked != Vector3(eye.x, eye.y, within) or _asked_large != only_large:
		_asked = Vector3(eye.x, eye.y, within)
		_asked_large = only_large
		_whole = _whole_and_due(eye, within, only_large)
		_drawn = 0
		_listed = 0
	while not _whole.is_empty():
		if _whole[-1].is_due(eye, within):
			_gather(_whole[-1], eye)
			return true
		_whole.pop_back()
	while _drawn < _rings.size():
		var ring: ScatterRing = _rings[-1 - _drawn if only_large else _drawn]
		if (ring.is_large or not only_large) and ring.is_due(eye, within):
			if not ring.lists.step(eye, ring.reach(within)):
				_gather(ring, eye)
			return true
		_drawn += 1
	if only_large:
		return false
	while _listed < _rings.size():
		var ring: ScatterRing = _rings[_listed]
		if (
			ring.is_seen_within(within)
			and ring.lists.step(eye, ring.reach(within) + _settings.list_ahead)
		):
			return true
		_listed += 1
	return false


func _gather(ring: ScatterRing, eye: Vector2) -> void:
	ring.gather(eye)
	if not ring.has_grown() and not _growing.has(ring):
		_growing.append(ring)


func _whole_and_due(eye: Vector2, within: float, only_large: bool) -> Array[ScatterRing]:
	var found: Array[ScatterRing] = _rings.filter(func(ring: ScatterRing) -> bool:
		return (
			(ring.is_large or not only_large) and ring.is_due(eye, within)
			and ring.lists.is_there(eye, ring.reach(within))
		))
	found.sort_custom(func(a: ScatterRing, b: ScatterRing) -> bool:
		return a.urgency(eye) < b.urgency(eye))
	return found


## Whether all that should be seen from `eye` nearer than `within` m is drawn.
func is_ready(eye: Vector2, within: float = INF) -> bool:
	return not _rings.any(
		func(ring: ScatterRing) -> bool: return ring.is_due(eye, within)
	)


## Whether something of that may be missing; with `only_large` of what shows
## from afar.
func is_late(eye: Vector2, within: float = INF, only_large: bool = false) -> bool:
	return _rings.any(func(ring: ScatterRing) -> bool:
		return (ring.is_large or not only_large) and ring.is_late(eye, within))


## Lets what came late grow up (ScatterRing.grow).
func grow(delta: float, is_hidden: bool) -> void:
	for index: int in range(_growing.size() - 1, -1, -1):
		_growing[index].grow(delta, is_hidden)
		if _growing[index].has_grown():
			_growing.remove_at(index)


func rings() -> Array[ScatterRing]:
	return _rings


## Does a small piece of the work of planning chunk `coord`, if it is not
## planned yet. Returns whether it is now.
func plan_chunk(coord: Vector2i) -> bool:
	if _plan.has_cell(coord):
		return true
	if not _jobs.has(coord):
		_jobs[coord] = _plan.plan_cell(coord)
	if not _jobs[coord].step():
		return false
	_jobs.erase(coord)
	return true


## The lists of `layer` in chunk `coord`, or null while the chunk is planned.
func _list_layer(coord: Vector2i, layer: StringName) -> Variant:
	if not plan_chunk(coord):
		return null
	var key: Vector3i = Vector3i(coord.x, coord.y, ScatterKit.layers().find(layer))
	if not _strewing.has(key):
		_strewing[key] = _plan.plan_scatter(coord, layer)
	if not _strewing[key].step():
		return null
	var here: Dictionary = {}
	var area: Rect2 = Rect2(Vector2(coord) * CHUNK, Vector2.ONE * CHUNK)
	var found: Dictionary[StringName, PackedFloat32Array] = _strewing[key].get_instances()
	_strewing.erase(key)
	for figure: StringName in found:
		here[figure] = ScatterTile.new(found[figure], area, _shares.get(figure, 1.0))
	return here


func _far_end(look: ScatterLook) -> float:
	var is_cut: bool = _in_browser and look.far != null
	return look.draw_to * (_settings.web_far_share if is_cut else 1.0)


## Figures that share a mesh at some distance share the ring as well.
func _add_level(
	layer: StringName, figures: Array[StringName], look: ScatterLook, mesh: Mesh,
	between: Vector2, casts: bool = false
) -> void:
	var shrink: float = 0.0
	if casts:
		shrink = minf(_settings.shadow_shrink, between.y) if between.y >= look.shadow_to else 0.0
	# A Vector2 keeps a distance less exactly than a number by itself.
	elif between.y >= _far_end(look) - ScatterRing.NEARLY:
		shrink = look.shrink
	for ring: ScatterRing in _rings:
		if ring.draws(mesh, between, casts):
			ring.figures.append_array(figures)
			return
	var largest: AABB = mesh.get_aabb()
	largest = AABB(largest.position * most_scale(figures), largest.size * most_scale(figures))
	var ring: ScatterRing = ScatterRing.new(
		mesh, SceneryMaterials.of(look.material), between, shrink, largest, casts,
		ScatterKit.DRAWN_ONLY.has(layer), _settings
	)
	ring.lists = _lists[layer]
	ring.figures = figures.duplicate()
	ring.is_large = not casts and not ScatterKit.DRAWN_ONLY.has(layer)
	add_ring(ring)


static func most_scale(figures: Array[StringName]) -> float:
	var most: float = 1.0
	for figure: StringName in figures:
		for size: int in range(1, ScatterKit.SIZES + 1):
			most = maxf(most, ScatterKit.scale_of(figure, size))
	return most
