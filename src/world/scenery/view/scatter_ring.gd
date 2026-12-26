class_name ScatterRing
extends Node3D
## Some figures of the scatter in one state of detail, wherever they are
## between two distances from the eye. All that share a mesh are one draw. Where
## they reach far or lie thickly they are in five sheets instead, to leave out
## those the eye does not look at (ScatterSails). Quarters would not do: they all
## meet at the eye, and what holds the eye is never left out.
##
## The shader decides for each instance whether it is drawn, by how far it is
## from the eye just now; what is gathered here reaches further by `slack` at
## either end, so that it needs doing only once in a while.

const SHADOWS_ONLY: GeometryInstance3D.ShadowCastingSetting = (
	GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
)
const DRAWN_FROM: StringName = &"drawn_from"
const DRAWN_TO: StringName = &"drawn_to"
const SHRINK: StringName = &"shrink_m"
const GROWN: StringName = &"grown"
const THINS_FROM: StringName = &"thins_from"
## Share of its slack the eye may walk before it is gathered anew; more of it
## before that is done with only the nearest of its lists there, for the rest
## would have to be gathered once more.
const WALKED: float = 0.5
const WALKED_AT_MOST: float = 0.8
## Distances within this of each other are the same, m.
const NEARLY: float = 0.01
## A ring with no more instances than this is gathered in one piece of work, and
## one with more fills so many at once: most rings near by have a few hundred,
## and are gathered every three metres.
const FILLED_AT_ONCE: int = 600

## The lists its figures are in: a dictionary of figure to ScatterTile for
## every square.
var lists: RoundTheEye
var figures: Array[StringName] = []
## Drawn from and to these distances from the eye, m.
var from: float = 0.0
var to: float = 0.0
var slack: float = 0.0
## Whether what it draws shows from afar, so that it comes before what does not.
var is_large: bool = true
## From this share of `to` on fewer and fewer are drawn, by their own number, as
## the shader has it; 1 for none before `to`.
var thins_from: float = 1.0

var _sheets: Array[ScatterSheet] = []
var _look: ShaderMaterial
var _batches: LateBatches
## Nearer than this nothing grows, m: it is there before the world is shown.
var _sight: float
## Half the side of the square in the middle, m.
var _hub: float
var _made_at: Vector2 = Vector2.INF
## Nothing was missing from its lists nearer to there than this, m.
var _whole_to: float = -INF
## Where the eye is that it is being gathered for, the squares still to be gone
## through for it, and how many of them at once.
var _gathers_at: Vector2 = Vector2.INF
var _gathers_to: float = -INF
var _squares: Array = []
var _at_once: int
## Sheets that are filled for it.
var _filled: int = 0


## `looks_like`: one of SceneryMaterials, which is copied. Over the last
## `shrink` m each instance shrinks away. `largest`: the box round the largest
## instance. `lies_thickly`: it is worth leaving out what is behind the eye.
func _init(
	mesh: Mesh, looks_like: ShaderMaterial, between: Vector2, shrink: float, largest: AABB,
	casts: bool, lies_thickly: bool, settings: SceneryViewSettings
) -> void:
	from = between.x
	to = between.y
	slack = settings.slack_for(to)
	_at_once = settings.squares_at_once
	_look = looks_like.duplicate()
	_look.set_shader_parameter(DRAWN_FROM, from)
	_look.set_shader_parameter(DRAWN_TO, to)
	_look.set_shader_parameter(SHRINK, shrink)
	_thin_out(shrink, settings.dense_to)
	_batches = LateBatches.new(settings.rise_seconds)
	_sight = settings.first_sight()
	var in_parts: bool = not casts and (lies_thickly or to > settings.parts_from)
	_hub = maxf((from - slack) * sqrt(0.5), settings.least_hub)
	for part: int in ScatterSails.COUNT + 1 if in_parts else 1:
		var sheet: ScatterSheet = ScatterSheet.new(mesh, _look, largest, settings.spare_room)
		sheet.cast_shadow = (
			SHADOWS_ONLY if casts
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		_sheets.append(sheet)
		add_child(sheet)


## Fewer and fewer of its plants are drawn toward its end (`thins_from`), none
## left out nearer than `dense_to`.
func _thin_out(shrink: float, dense_to: float) -> void:
	var told: Variant = _look.get_shader_parameter(THINS_FROM)
	if shrink <= 0.0 or told == null:
		return
	thins_from = maxf(told, dense_to / to) if to > dense_to else told
	_look.set_shader_parameter(THINS_FROM, thins_from)


## How far from the eye its lists have to be there, m, for whoever wants to see
## what is nearer than `within`.
func reach(within: float = INF) -> float:
	return minf(to, within) + slack


## The least own number (ScatterTile.OWN_NUMBER) of what is still drawn at
## `away` m, or a little nearer: until it is gathered anew the eye may come so
## close.
func least_own(away: float) -> float:
	if thins_from >= 1.0:
		return 0.0
	return ((away - slack) / to - thins_from) / (1.0 - thins_from)


## Whether it draws anything nearer than `within` m.
func is_seen_within(within: float) -> bool:
	return from < within


## Whether the eye, now at `eye`, has come so far that it wants gathering
## anew, or it is still being gathered. Only what it draws nearer than `within`
## m counts.
func is_due(eye: Vector2, within: float = INF) -> bool:
	if not is_seen_within(within):
		return false
	var walked: float = slack * (WALKED if to <= within else WALKED_AT_MOST)
	return (
		not _made_at.is_finite() or _made_at.distance_to(eye) >= walked
		or _whole_to < reach(within) - NEARLY
	)


## Whether something may be missing nearer than `within` m that should be seen
## from `eye`.
func is_late(eye: Vector2, within: float = INF) -> bool:
	if not is_seen_within(within):
		return false
	if not _made_at.is_finite():
		return true
	var moved: float = _made_at.distance_to(eye)
	return moved > slack or _whole_to < minf(to, within) + moved - NEARLY


## How near the eye, at `eye`, is to where something would be missing: at 1 it
## is there. What has been begun is ended first.
func urgency(eye: Vector2) -> float:
	return INF if _gathers_at.is_finite() else _made_at.distance_to(eye) / slack


## Goes through some more squares of the lists for an eye at `eye`, or fills
## some of its sheets; what was drawn stays until the last of them. What is not
## in its lists yet is left out, and is_due() goes on until it is.
func gather(eye: Vector2) -> void:
	if not _gathers_at.is_finite() or _gathers_at.distance_to(eye) >= slack * WALKED:
		_gathers_at = eye
		_filled = 0
		_gathers_to = lists.there_to(eye)
		_squares = lists.between(eye, from - slack, reach())
		_batches.begin()
		for sheet: ScatterSheet in _sheets:
			sheet.begin()
	if not _squares.is_empty():
		for turn: int in mini(_at_once, _squares.size()):
			_hand_out(_squares.pop_back())
		if not _squares.is_empty() or _count_in(_sheets) > FILLED_AT_ONCE:
			return
	var done: int = 0
	while _filled < _sheets.size():
		done += _count_in([_sheets[_filled]])
		_sheets[_filled].finish(_gathers_at, reach())
		_filled += 1
		if done > FILLED_AT_ONCE and _filled < _sheets.size():
			return
	for sheet: ScatterSheet in _sheets:
		sheet.change_over()
	_made_at = _gathers_at
	_whole_to = _gathers_to
	_batches.change_over()
	_look.set_shader_parameter(GROWN, _batches.grown())
	_gathers_at = Vector2.INF


## Lets what came late grow up for `delta` s more, or at once if nobody sees
## any of it.
func grow(delta: float, is_hidden: bool) -> void:
	if _batches.step(delta, is_hidden):
		_look.set_shader_parameter(GROWN, _batches.grown())


## Whether all it has stands as it does for good.
func has_grown() -> bool:
	return _batches.is_whole()


static func _count_in(some: Array[ScatterSheet]) -> int:
	var count: int = 0
	for sheet: ScatterSheet in some:
		count += sheet.gathered()
	return count


func _hand_out(square: Dictionary) -> void:
	for figure: StringName in figures:
		var tile: ScatterTile = square.get(figure)
		if tile != null:
			tile.hand_out(self, _gathers_at, from - slack, reach(), _batch_of(tile.area))


func _batch_of(area: Rect2) -> int:
	var nearest: float = RoundTheEye.nearest(area, _gathers_at)
	return _batches.number_of(area.position, (
		nearest >= _sight and nearest < to and RoundTheEye.furthest(area, _gathers_at) > from
	))


## The sheet for what stands round `middle`.
func sheet_for(middle: Vector2, eye: Vector2) -> ScatterSheet:
	return _sheets[0 if _sheets.size() == 1 else ScatterSails.of(middle - eye, _hub)]


## The one for all parts of `area`, which are of `size`, or null if there is
## none.
func sheet_for_all(area: Rect2, size: Vector2, eye: Vector2) -> ScatterSheet:
	if _sheets.size() == 1:
		return _sheets[0]
	var sail: int = ScatterSails.of_all(Rect2(area.position - eye, area.size), size, _hub)
	return null if sail == ScatterSails.NONE else _sheets[sail]


## Another world: draws nothing until it is gathered anew.
func forget() -> void:
	_made_at = Vector2.INF
	_whole_to = -INF
	_gathers_at = Vector2.INF
	_squares = []
	_batches.forget()
	for sheet: ScatterSheet in _sheets:
		sheet.empty()


## Whether it is the ring for `mesh` between those distances already.
func draws(mesh: Mesh, between: Vector2, casts: bool) -> bool:
	return (
		_sheets[0].multimesh.mesh == mesh and Vector2(from, to) == between
		and casts == (_sheets[0].cast_shadow == SHADOWS_ONLY)
	)


func sheets() -> Array[ScatterSheet]:
	return _sheets
