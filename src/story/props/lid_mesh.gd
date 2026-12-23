class_name LidMesh
extends RefCounted
## The sheet steel a lid is made of: four square leaves hinged together, each
## a thin sheet with an angle-iron rim, a rib across it and its outer corner
## cut off. Made once and shared by every lid.
##
## A leaf lies in one quarter of the ground round the lid's middle, from
## y = 0 to LEAF_THICKNESS.

## Half the width of an open lid, m: also the width of a folded one.
const HALF_WIDTH: float = 0.95
const CUT_CORNER: float = 0.3
## Four of these high, folded, m.
const LEAF_THICKNESS: float = 0.024
const SHEET: float = 0.005
const RIM_WIDTH: float = 0.045
const RIB_WIDTH: float = 0.05
const HANDLE: Vector3 = Vector3(0.26, 0.018, 0.022)
const HANDLE_RISE: float = 0.05
const STEEL: Material = preload("res://src/story/props/materials/lid_steel.tres")
const PAINT: Material = preload("res://src/story/props/materials/lid_paint.tres")

static var _leaves: Dictionary[Vector2i, ArrayMesh] = {}


## The leaf in the quarter that `quarter` (x and z, each 1 or -1) points to.
static func leaf(quarter: Vector2i) -> ArrayMesh:
	if not _leaves.has(quarter):
		_leaves[quarter] = _make(quarter)
	return _leaves[quarter]


## The edge of an open lid seen from above, m.
static func outline() -> PackedVector2Array:
	var full: float = HALF_WIDTH
	var cut: float = HALF_WIDTH - CUT_CORNER
	return [
		Vector2(cut, full), Vector2(-cut, full), Vector2(-full, cut), Vector2(-full, -cut),
		Vector2(-cut, -full), Vector2(cut, -full), Vector2(full, -cut), Vector2(full, cut),
	]


static func _make(quarter: Vector2i) -> ArrayMesh:
	var sign: Vector2 = Vector2(quarter)
	var cut: float = HALF_WIDTH - CUT_CORNER
	var corners: Array[Vector2] = [
		Vector2.ZERO, Vector2(HALF_WIDTH, 0.0), Vector2(HALF_WIDTH, cut),
		Vector2(cut, HALF_WIDTH), Vector2(0.0, HALF_WIDTH),
	]
	var steel: SolidBuilder = SolidBuilder.new()
	var paint: SolidBuilder = SolidBuilder.new()
	var sheet: PackedVector2Array = []
	for corner: Vector2 in corners:
		sheet.append(corner * sign)
	steel.add_prism(sheet, 0.0, SHEET)
	for index: int in corners.size():
		var from: Vector2 = corners[index]
		var to: Vector2 = corners[(index + 1) % corners.size()]
		var inward: Vector2 = (to - from).orthogonal().normalized() * -RIM_WIDTH * 0.5
		# The rims along the hinges are bare, those at the lid's edge painted.
		var is_edge: bool = index > 0 and index < corners.size() - 1
		var rim: SolidBuilder = paint if is_edge else steel
		rim.add_bar((from + inward) * sign, (to + inward) * sign, RIM_WIDTH, SHEET, LEAF_THICKNESS)
	var rib_end: Vector2 = Vector2.ONE * (HALF_WIDTH - CUT_CORNER * 0.5 - RIM_WIDTH)
	steel.add_bar(Vector2.ONE * 0.06 * sign, rib_end * sign, RIB_WIDTH, SHEET, LEAF_THICKNESS * 0.8)
	var across: Vector2 = Vector2(HALF_WIDTH - RIM_WIDTH, RIM_WIDTH)
	steel.add_bar(across * sign, Vector2(across.y, across.x) * sign, RIB_WIDTH, SHEET, LEAF_THICKNESS * 0.7)
	if quarter.x > 0:
		_add_handle(steel, sign)
	var mesh: ArrayMesh = ArrayMesh.new()
	steel.commit(mesh, STEEL)
	paint.commit(mesh, PAINT)
	return mesh


## A bow of round iron under the leaf, by which a folded lid is carried: the
## leaves on the right end up as its top and its bottom.
static func _add_handle(steel: SolidBuilder, sign: Vector2) -> void:
	var middle: Vector2 = Vector2.ONE * HALF_WIDTH * 0.5 * sign
	var half: Vector2 = Vector2(HANDLE.x * 0.5, 0.0)
	steel.add_bar(middle - half, middle + half, HANDLE.z, -HANDLE_RISE, HANDLE.y - HANDLE_RISE)
	for end: float in [-1.0, 1.0]:
		var foot: Vector2 = middle + half * end
		var inside: Vector2 = foot - Vector2(HANDLE.y * end, 0.0)
		steel.add_bar(foot, inside, HANDLE.z, -HANDLE_RISE, 0.0)
