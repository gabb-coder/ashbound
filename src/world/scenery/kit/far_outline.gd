class_name FarOutline
extends RefCounted
## What a place is from far off and from very far off: a few shapes that have its
## outline, made of all its boxes. The lengths and storeys of a wall become one
## box, a gable one slab, a dead tree one tapering bar. To pick a few of the boxes
## themselves will not do: those that show most are the walls of the ground floor,
## and a house without its roof and its chimney is another house.
##
## Worked out once for a place, a little at a time.

const SETTINGS: FarOutlineSettings = preload(
	"res://src/world/scenery/kit/default_far_outline.tres"
)
## So many shapes are drawn in one step.
const FORMS_A_STEP: int = 10
## A gable is of at least so many boxes, side by side in one plane: their axes
## lean no further apart than this, as a cosine, and are no further off, m.
const GABLE_BOXES: int = 3
const ONE_WAY: float = 0.99
const ONE_PLANE: float = 0.1

var _forms: Array[FarForm] = []
var _merge: FarMerge
## Those that are still to be drawn.
var _order: Array[FarForm] = []


## `boxes` are of `piece`, in the frame of the place.
func add(piece: SceneryPiece, boxes: Array[ScenerySolid]) -> void:
	var outline: PackedVector2Array = _gable(boxes)
	if not outline.is_empty():
		_keep(FarForm.slab(boxes[0], outline, piece.ground), piece, boxes[0], null)
		return
	var last: FarForm = null
	for solid: ScenerySolid in boxes:
		var form: FarForm = FarBar.of(solid, SETTINGS)
		if form == null:
			form = (
				FarForm.rock(solid, piece.ground) if solid.narrows > 0.0
				else FarBlock.of(solid, piece.ground)
			)
		_keep(form, piece, solid, last)
		last = form


## Does one small piece of the work: has some of them become one until all of them
## are `most_triangles`. Returns whether that was the last.
func merge(most_triangles: int) -> bool:
	if _merge == null:
		_merge = FarMerge.new(_forms, SETTINGS)
	return _merge.step(most_triangles)


## Draws a few of those that show most and highest, as many as `most_triangles`
## allow, or up to `times` as many if too much would be missing. Returns whether
## those were the last.
func draw(mesh: KitMesh, most_triangles: int, times: float = 1.0) -> bool:
	if _order.is_empty():
		_order = _pick(_merge.forms(), most_triangles, roundi(most_triangles * times))
	for count: int in mini(FORMS_A_STEP, _order.size()):
		_order.pop_back().draw(mesh)
	return _order.is_empty()


static func _pick(all: Array[FarForm], enough: int, most: int) -> Array[FarForm]:
	var picked: Array[FarForm] = []
	var highest: FarForm = null
	var hidden: float = 0.0
	var count: int = 0
	for form: FarForm in all:
		hidden += form.covers
		count += form.triangles()
		if highest == null or form.height() > highest.height():
			highest = form
	if highest == null or count <= enough:
		return all
	count = 0
	var may_hide: float = hidden * SETTINGS.leaves
	var worth: PackedFloat32Array = PackedFloat32Array()
	for form: FarForm in all:
		var height: float = form.height() / maxf(highest.height(), 0.001)
		worth.append(INF if form == highest else form.covers * (
			1.0 + SETTINGS.height_counts * height * height
		) / form.triangles())
	var order: PackedInt32Array = FarMerge.in_order(worth)
	order.reverse()
	for index: int in order:
		var form: FarForm = all[index]
		var with_it: int = count + form.triangles()
		if with_it > enough and (hidden <= may_hide or with_it > most):
			continue
		picked.append(form)
		count = with_it
		hidden -= form.covers
	return picked


## `last`: the one before it of the same piece, if any.
func _keep(form: FarForm, piece: SceneryPiece, solid: ScenerySolid, last: FarForm) -> void:
	if last != null and last.surface == solid.surface.id:
		form.look_as(last, piece, solid)
	else:
		form.look_like(piece, solid)
	form.ground = piece.ground
	_forms.append(form)


## What `boxes` look like together from the front of the first of them, if they
## make up one gable; otherwise nothing.
static func _gable(boxes: Array[ScenerySolid]) -> PackedVector2Array:
	if boxes.size() < GABLE_BOXES:
		return PackedVector2Array()
	var frame: Transform3D = boxes[0].at.affine_inverse()
	var points: PackedVector2Array = PackedVector2Array()
	var filled: float = 0.0
	for solid: ScenerySolid in boxes:
		var there: Transform3D = frame * solid.at
		if (
			absf(there.basis.z.z) < ONE_WAY or absf(there.origin.z) > ONE_PLANE
			or solid.surface != boxes[0].surface or solid.narrows > 0.0
		):
			return PackedVector2Array()
		for corner: Vector2 in _front(solid):
			var at: Vector3 = there * Vector3(corner.x, corner.y, 0.0)
			points.append(Vector2(at.x, at.y))
		filled += solid.half.x * solid.half.y * 4.0
	var outline: PackedVector2Array = Geometry2D.convex_hull(points)
	outline.resize(outline.size() - 1)
	if filled < FarForm.area_of(outline) * SETTINGS.gable_filled:
		return PackedVector2Array()
	return _fewer(outline)


## `outline` without the corners that hardly count.
static func _fewer(outline: PackedVector2Array) -> PackedVector2Array:
	while outline.size() > 3:
		var least: float = INF
		var which: int = 0
		for index: int in outline.size():
			var corner: Vector2 = outline[index]
			var next: Vector2 = outline[(index + 1) % outline.size()]
			var area: float = absf((corner - outline[index - 1]).cross(next - corner)) * 0.5
			if area < least:
				least = area
				which = index
		if least > SETTINGS.corner_m2:
			break
		outline.remove_at(which)
	return outline


## The corners of the front of `solid`, along its own axes.
static func _front(solid: ScenerySolid) -> PackedVector2Array:
	var x: float = solid.half.x
	var y: float = solid.half.y
	return PackedVector2Array([
		Vector2(-x, -y), Vector2(x, -y), Vector2(x, y), Vector2(-x, y),
	])
