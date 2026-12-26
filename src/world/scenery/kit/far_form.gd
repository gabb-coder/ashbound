class_name FarForm
extends RefCounted
## One of the few shapes a place is from very far off (FarOutline): two rings of
## corners with flat faces between them, and closed at an end that is seen. A
## gable is two outlines of it, a rock two rings, one narrower than the other.
## FarBlock and FarBar are those that can take others in (FarMerge).

## So many times that a photo is as wide as SMOOTH shows it on a face of a metre.
const FINER: float = 100.0
const ROCK_SIDES: int = 5
const CORNERS_OF_A_FACE: int = 4
## Seen from any side on the mean, of what is seen from the front and from the
## side added up.
const FROM_ANY_SIDE: float = 0.7
## Something of each is taken to show, m2, even of what is all in the ground: its
## colour is weighed by that.
const LEAST_COVERS: float = 0.001

## What it is drawn as: the sum of the tints that went into it, each times what
## it covers, and how much that is, m2.
var tints: Vector3 = Vector3.ZERO
var covers: float = 0.0
var ash: float = 1.0
var course: float = 0.0
var is_masonry: bool = false
var surface: StringName = &""
## The corners of either end, clockwise as seen from outside the first.
var ends: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var is_closed: Array[bool] = [true, true]
## Where it is in the frame of the place.
var bounds: AABB = AABB()
## How high the ground is there, m: hardly ever at 0 where a place stands on a
## slope.
var ground: float = 0.0


## What `solid`, a box of `piece`, is drawn as.
func look_like(piece: SceneryPiece, solid: ScenerySolid) -> void:
	var tint: Color = SceneryKit.far_tint(piece, solid.surface)
	tints = Vector3(tint.r, tint.g, tint.b) * covers
	ash = piece.ash * FarLook.ash_share(piece.module, solid.surface)
	is_masonry = FarLook.is_masonry(piece.module, solid.surface)
	course = 0.0 if is_masonry else FarLook.course_of(piece.module, solid)
	surface = solid.surface.id


## The same for one more box of the piece that `other` is of, made of the same.
func look_as(other: FarForm, piece: SceneryPiece, solid: ScenerySolid) -> void:
	tints = other.tints * (covers / other.covers)
	ash = other.ash
	is_masonry = other.is_masonry
	course = 0.0 if is_masonry else FarLook.course_of(piece.module, solid)
	surface = other.surface


## Whether it is made of the same as `other`, and of the same colour: a slate
## roof is no wall.
func is_like(other: FarForm, settings: FarOutlineSettings) -> bool:
	if surface != other.surface or is_masonry != other.is_masonry:
		return false
	var own: float = _brightness()
	var its: float = other._brightness()
	return absf(own - its) <= settings.tints_apart * maxf(own, its)


## How much more there would be to see, m2, if it took `other` in; INF if it
## cannot.
func cost_of(_other: FarForm, _settings: FarOutlineSettings) -> float:
	return INF


## Takes in `other`, which is of its own kind.
func take(_other: FarForm) -> void:
	pass


## `other` is a part of it now.
func take_look_of(other: FarForm) -> void:
	if other.covers > covers:
		ash = other.ash
		course = other.course
	ground = lerpf(ground, other.ground, other.covers / (covers + other.covers))
	tints += other.tints
	covers += other.covers


## How high it stands out of the ground, m.
func height() -> float:
	return maxf(bounds.end.y - ground, 0.0)


func triangles() -> int:
	var faces: int = ends[0].size()
	for end: int in ends.size():
		if is_closed[end]:
			faces += _faces_of_end(ends[end].size())
	return faces * 2


func draw(mesh: KitMesh) -> void:
	_begin(mesh)
	var first: int = mesh.corner_count()
	var near: PackedVector3Array = ends[0]
	var far: PackedVector3Array = ends[1]
	var count: int = near.size()
	for index: int in count:
		var next: int = (index + 1) % count
		mesh.quad(near[next], near[index], far[index], far[next])
	if is_closed[0]:
		_close(mesh, near)
	if is_closed[1]:
		far = far.duplicate()
		far.reverse()
		_close(mesh, far)
	if not is_masonry and course == 0.0:
		mesh.finer(first, Vector2.ONE * FINER)
	mesh.gloss = 0.0


## A rock or a heap. `on`: how high the ground is there, m.
static func rock(solid: ScenerySolid, on: float = 0.0) -> FarForm:
	var form: FarForm = FarForm.new()
	form.ground = on
	for index: int in ROCK_SIDES:
		var out: Vector2 = Vector2.from_angle(TAU * index / ROCK_SIDES)
		var foot: Vector3 = Vector3(out.x, -1.0, out.y) * solid.half
		var head: Vector3 = foot * lerpf(1.0, 0.4, solid.narrows)
		head.y = solid.half.y
		form.ends[0].append(solid.at * head)
		form.ends[1].append(solid.at * foot)
	form.is_closed[1] = false
	form.covers = (
		FROM_ANY_SIDE * solid.half.y * 4.0 * (solid.half.x + solid.half.z)
		* lerpf(1.0, 0.7, solid.narrows)
	)
	form._bound()
	form.covers = maxf(form.covers * form._over_ground(), LEAST_COVERS)
	return form


## A slab as thick as `solid` whose front has the `outline`, given along the axes
## of it and from its middle, and anticlockwise.
static func slab(
	solid: ScenerySolid, outline: PackedVector2Array, on: float = 0.0
) -> FarForm:
	var form: FarForm = FarForm.new()
	form.ground = on
	var low: Vector2 = Vector2.INF
	var high: Vector2 = -Vector2.INF
	for index: int in range(outline.size() - 1, -1, -1):
		var point: Vector2 = outline[index]
		low = low.min(point)
		high = high.max(point)
		form.ends[0].append(solid.at * Vector3(point.x, point.y, solid.half.z))
		form.ends[1].append(solid.at * Vector3(point.x, point.y, -solid.half.z))
	form.covers = FROM_ANY_SIDE * (
		area_of(outline) + solid.half.z * 2.0 * (high.y - low.y)
	)
	form._bound()
	form.covers = maxf(form.covers * form._over_ground(), LEAST_COVERS)
	return form


static func area_of(outline: PackedVector2Array) -> float:
	var sum: float = 0.0
	for index: int in outline.size():
		sum += outline[index - 1].cross(outline[index])
	return absf(sum) * 0.5


func _bound() -> void:
	bounds = AABB(ends[0][0], Vector3.ZERO)
	for end: PackedVector3Array in ends:
		for corner: Vector3 in end:
			bounds = bounds.expand(corner)


## The share of its height that is out of the ground.
func _over_ground() -> float:
	return minf(height() / maxf(bounds.size.y, 0.001), 1.0)


func _brightness() -> float:
	return (tints.x + tints.y + tints.z) / covers


## Sets `mesh` to what it is drawn as.
func _begin(mesh: KitMesh) -> void:
	var tint: Vector3 = tints / covers
	mesh.tint = Color(tint.x, tint.y, tint.z)
	mesh.ash = ash
	mesh.gloss = course


static func _faces_of_end(corners: int) -> int:
	return ceili((corners - 2) / 2.0)


static func _close(mesh: KitMesh, end: PackedVector3Array) -> void:
	for face: int in _faces_of_end(end.size()):
		var at: int = face * 2 + 1
		mesh.quad(end[0], end[at], end[at + 1], end[mini(at + 2, end.size() - 1)])
