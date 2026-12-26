class_name PlaceView
extends Node3D
## One place of the open land as it is drawn: in full near by, as one plain
## mesh from afar. The plain one gives way only once the full one is there, so
## that nothing is missing in between. It can be given another place at any
## time; its nodes are kept.
##
## Both change over by how far the middle of the same box is from the eye,
## which the engine looks at in every frame.

## A mesh cannot be of no height at all.
const LEAST_RISEN: float = 0.05

## The place, canonical: its middle, on the ground.
var frame: Transform3D
var is_small: bool = false
## About how many triangles its plain mesh may have.
var far_triangles: int
## And how many of them where it is drawn with others and very far off.
var coarse_triangles: int
## How many boxes of it are drawn in one step.
var far_boxes_a_step: int = FarJoin.BOXES_A_STEP
## From the eye to its middle when that was last looked at, m.
var away: float = INF
## Which square of the land it lies in, and how near that comes to the eye, m
## (FarPlaces).
var square: Vector2i = Vector2i.ZERO
var square_away: float = INF
## Whether its plain mesh is made, but not to be seen before all of its square
## is.
var is_waiting: bool = false:
	set(value):
		is_waiting = value
		_far.visible = not (is_waiting or is_drawn_with_others)
## How much of its full height its plain mesh has come up to, 0 to 1.
var risen: float = 1.0
## Whether its plain mesh is drawn together with others (FarPlaces).
var is_drawn_with_others: bool = false:
	set(value):
		is_drawn_with_others = value
		_far.visible = not (is_waiting or is_drawn_with_others)

var _settings: SceneryViewSettings
var _in_browser: bool
var _pieces: Array[SceneryPiece] = []
## How high the lowest of them stands, m.
var _foot: float = 0.0
var _join: SiteMesh
var _far_join: FarJoin
var _is_near_there: bool = false
var _is_far_there: bool = false
## Its plain mesh as arrays, turned as the place is.
var _far_surface: Array = []
var _coarse_surface: Array = []
## One for each material, as many as any place here has had.
var _near: Array[MeshInstance3D] = []
var _shadow: MeshInstance3D
var _far: MeshInstance3D
## What the wind moves here, while it is seen in full.
var _air: AirMovers = AirMovers.new()


func _init(settings: SceneryViewSettings, in_browser: bool) -> void:
	_settings = settings
	_in_browser = in_browser
	far_triangles = settings.far_triangles
	coarse_triangles = settings.coarse_triangles
	_shadow = _add_figure(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_far = _add_figure(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_far.visibility_range_end = settings.far_to
	add_child(_air)


## Is the place made up of `pieces`, given in a frame that stands at `at`, from
## now on. A small one has no plain mesh.
func take(pieces: Array[SceneryPiece], at: Transform3D, small: bool) -> void:
	frame = at
	transform = at
	is_small = small
	square = Vector2i((middle() / FarPlaces.SIDE).floor())
	_pieces = pieces
	_foot = INF
	for piece: SceneryPiece in pieces:
		_foot = minf(_foot, piece.at.origin.y)


func let_go() -> void:
	drop_near()
	_pieces = []
	_far_join = null
	_far.mesh = null
	_far_surface = []
	_coarse_surface = []
	_is_far_there = false
	is_waiting = false
	rise(1.0)


func middle() -> Vector2:
	return Vector2(frame.origin.x, frame.origin.z)


## Whether anything is still to be made for an eye `away` m off.
func wants_near() -> bool:
	return not _is_near_there and away <= near_reach() + _settings.join_ahead


func wants_far() -> bool:
	return not is_small and not _is_far_there


func is_near_there() -> bool:
	return _is_near_there


func near_reach() -> float:
	return _settings.near_reach(is_small, _in_browser)


## Whether it is drawn as it looks from `away` m off.
func is_ready() -> bool:
	if away <= near_reach():
		return _is_near_there
	return is_small or away > _settings.far_to or _is_far_there


## Does one small piece of the work on the full mesh.
func step_near() -> void:
	if _join == null:
		_join = SiteMesh.new(_pieces)
		# A large block of a place has more that casts a shadow than a cairn has.
		_join.most_plain_triangles = maxi(_join.most_plain_triangles, far_triangles)
		_join.moving = _air.among(_pieces)
	if not _join.is_done():
		_join.step()
		return
	_show_near(_join.near_meshes(), _join.shadow_mesh())
	_air.take(_pieces, near_reach())
	_join = null


## Does one small piece of the work on the plain one.
func step_far() -> void:
	if _far_join == null:
		_far_join = FarJoin.new(_pieces, far_triangles, coarse_triangles)
		_far_join.boxes_a_step = far_boxes_a_step
	if not _far_join.step():
		return
	_far.mesh = _far_join.mesh()
	_far_surface = _far_join.surface(frame.basis)
	_coarse_surface = _far_join.coarse_surface(_far_surface, frame.basis)
	_far_join = null
	_is_far_there = true


## Has the plain mesh stand `share` of its height above its lowest piece, so that
## no part of it comes down from the air. Returns whether that is all of it.
func rise(share: float) -> bool:
	risen = clampf(share, LEAST_RISEN, 1.0)
	var height: float = smoothstep(0.0, 1.0, risen) if risen < 1.0 else 1.0
	_far.scale.y = height
	_far.position.y = _foot * (1.0 - height)
	return risen >= 1.0


## How far the top of its plain mesh is above its lowest piece, m.
func height() -> float:
	return _far.mesh.get_aabb().end.y - _foot if _far.mesh != null else 0.0


func is_far_there() -> bool:
	return _is_far_there


func far_surface(is_coarse: bool) -> Array:
	return _coarse_surface if is_coarse else _far_surface


## Lets the full mesh go.
func drop_near() -> void:
	if _join == null and not _is_near_there:
		return
	_join = null
	_air.let_go()
	_is_near_there = false
	for figure: MeshInstance3D in _near + [_shadow]:
		figure.mesh = null
	_far.visibility_range_begin = 0.0
	_far.custom_aabb = AABB()


func _show_near(meshes: Dictionary[StringName, ArrayMesh], shadow: ArrayMesh) -> void:
	var box: AABB = AABB()
	for mesh: ArrayMesh in meshes.values() + [shadow, _far.mesh]:
		if mesh != null:
			box = mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mesh.get_aabb())
	while _near.size() < meshes.size():
		_near.append(_add_figure(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	var ids: Array[StringName] = meshes.keys()
	for index: int in ids.size():
		_near[index].mesh = meshes[ids[index]]
		_near[index].visibility_range_end = near_reach()
	_shadow.mesh = shadow
	_shadow.visibility_range_end = _settings.shadow_reach(is_small, _in_browser)
	for figure: MeshInstance3D in _near + [_shadow, _far]:
		figure.custom_aabb = box
	_far.visibility_range_begin = near_reach()
	_is_near_there = true


func _add_figure(casts: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
	var figure: MeshInstance3D = MeshInstance3D.new()
	figure.cast_shadow = casts
	figure.layers = SceneryViewSettings.RENDER_LAYER
	add_child(figure)
	return figure
