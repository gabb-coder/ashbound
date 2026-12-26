class_name KitHamletStump
extends RefCounted
## The lower half of a windmill's tower that came down: eight-sided like the
## whole one (KitHamletTowers), its wall torn off slantwise from nearly three
## storeys down to less than one, its inside full of its own stones up to the
## lowest edge. No doorway: that is under the stones.
##
## `size`: how wide its foot is and how high its highest corner.

const MODULES: Dictionary[StringName, Vector3] = {&"tower_torn": Vector3(5.6, 7.6, 5.6)}
const RAISED: Array[StringName] = []
const SIDES: int = 8
## Half of a square whose corners, turned by half a side, lie on the corners
## of an eight-sided wall, as a share of how far out the wall's faces are. Two
## such squares are as round as it from far off, and shade none of its faces.
const SQUARE: float = 0.765
## Every side is torn off at two heights.
const COLUMNS: int = 2
const THICK: float = 0.75
## How much narrower it gets, for each metre up, on every side, m.
const LEAN: float = 0.055
## What is left of its height, column by column round it from the highest: the
## way a wall of rings comes down, down one flank steeply and up the other.
const LEFT: PackedFloat32Array = [
	1.0, 0.98, 0.93, 0.8, 0.63, 0.5, 0.41, 0.35, 0.32, 0.31, 0.33, 0.4, 0.54, 0.74, 0.88, 0.96,
]
## And how much more or less of it chance leaves, m.
const TEAR: float = 0.24
const WINDOW: Vector2 = Vector2(0.62, 0.95)


static func build(work: KitWork, _module: StringName) -> void:
	var tops: PackedFloat32Array = PackedFloat32Array()
	var low: float = INF
	for share: float in LEFT:
		tops.append(share * work.size.y - work.rng.randf() * TEAR)
		low = minf(low, tops[-1])
	low -= 0.3
	_foot(work, low)
	for index: int in LEFT.size():
		_column(work, index, tops, low)
	if work.is_drawn:
		_fill(work, low)
		_window(work, 0, low + 0.5)
		_window(work, 6, 1.7)


## How far out its face is `up` m over the ground.
static func _out(work: KitWork, up: float) -> float:
	return work.size.x * 0.5 - LEAN * up


## Below its lowest edge it is full, up to the inner half of its wall.
static func _foot(work: KitWork, low: float) -> void:
	var out: float = _out(work, low) - THICK * 0.5
	for pair: int in SIDES / 2:
		work.solid(
			Vector3(0.0, (low - KitWork.FOUNDATION) * 0.5, 0.0),
			Vector3(out * 2.0 * tan(PI / SIDES), low + KitWork.FOUNDATION, out * 2.0),
			KitWork.STONE, Basis(Vector3.UP, pair * TAU / SIDES)
		)
	out = _out(work, low) * SQUARE
	for turned: float in [PI / SIDES, PI * 3.0 / SIDES]:
		work.plains.append(ScenerySolid.make(
			Transform3D(
				Basis(Vector3.UP, turned), Vector3(0.0, (low - KitWork.FOUNDATION) * 0.5, 0.0)
			),
			Vector3(out, (low + KitWork.FOUNDATION) * 0.5, out), KitWork.STONE
		))


## Half a side of it, from the ground to where it is torn off.
static func _column(work: KitWork, index: int, tops: PackedFloat32Array, low: float) -> void:
	var turn: Basis = Basis(Vector3.UP, (index / COLUMNS) * TAU / SIDES)
	var top: float = tops[index]
	var side: float = float(index % COLUMNS) - 1.0
	var half: float = tan(PI / SIDES)
	var face: Callable = func(share: float, up: float, inward: float) -> Vector3:
		var out: float = _out(work, up)
		return turn * Vector3((side + share) * half * out, up, out - inward)
	var foot: float = -KitWork.FOUNDATION
	var middle: Vector3 = (face.call(0.5, foot, THICK * 0.5) + face.call(0.5, top, THICK * 0.5)) * 0.5
	var leaning: Basis = turn * Basis(Vector3.RIGHT, -atan(LEAN))
	var wide: float = half * _out(work, (foot + top) * 0.25)
	work.solid(middle, Vector3(wide, top - foot, THICK), KitWork.STONE, leaning)
	if index % COLUMNS == 0 and tops[index] > work.size.y * 0.6:
		work.plains.append(ScenerySolid.make(
			Transform3D(leaning, middle + turn.x * wide * 0.5),
			Vector3(wide * 2.0, top - foot, THICK) * 0.5, KitWork.STONE
		))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.ash = 0.0
	by.tint = work.stone_tint * by.rng.randf_range(0.82, 0.9)
	var singe: Vector4 = Vector4(work.soot(0.9), work.soot(0.9), work.soot(0.1), work.soot(0.1))
	by.quad(
		face.call(0.0, top, 0.0), face.call(1.0, top, 0.0), face.call(1.0, foot, 0.0),
		face.call(0.0, foot, 0.0), Vector2(index * 1.15, -top), singe
	)
	by.tint = work.stone_tint * 0.7
	by.quad(
		face.call(1.0, top, THICK), face.call(0.0, top, THICK), face.call(0.0, low, THICK),
		face.call(1.0, low, THICK), Vector2(index * 1.15 + 0.7, -top), singe
	)
	# Where the next is torn off lower one sees how thick the wall is.
	var after: float = tops[(index + 1) % tops.size()]
	var before: float = tops[posmod(index - 1, tops.size())]
	if after < top:
		by.quad(
			face.call(1.0, top, 0.0), face.call(1.0, top, THICK), face.call(1.0, after, THICK),
			face.call(1.0, after, 0.0), Vector2(0.4, -top), singe
		)
	if before < top:
		by.quad(
			face.call(0.0, top, THICK), face.call(0.0, top, 0.0), face.call(0.0, before, 0.0),
			face.call(0.0, before, THICK), Vector2(1.6, -top), singe
		)
	_torn(work, turn, wide, face.call(0.5, top, THICK * 0.5))


## The last stones of a column, loose in their bed.
static func _torn(work: KitWork, turn: Basis, wide: float, at: Vector3) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	for number: int in 2:
		var tall: float = by.rng.randf_range(0.2, 0.34)
		work.stone(
			at + turn * Vector3(
				(number - 0.5) * wide * 0.46, by.rng.randf_range(-0.17, -0.12),
				by.rng.randf_range(-0.04, 0.04)
			),
			Vector3(wide * 0.47, tall, THICK - 0.06),
			turn * Basis(Vector3.UP, by.rng.randf_range(-0.06, 0.06))
		)


## What fell inward lies as high as the lowest edge.
static func _fill(work: KitWork, low: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.45
	var reach: float = _out(work, low) / cos(PI / SIDES)
	var points: Array[Vector3] = []
	for corner: int in SIDES:
		var way: Vector2 = Vector2.from_angle((corner + 0.5) * TAU / SIDES) * reach
		points.append(Vector3(way.x, low, way.y))
	for piece: int in [1, 3, 5]:
		by.quad(points[0], points[piece], points[piece + 1], points[(piece + 2) % SIDES])


## A narrow window in the middle of `side`, `up` m over the ground, boarded up.
static func _window(work: KitWork, side: int, up: float) -> void:
	var turn: Basis = Basis(Vector3.UP, side * TAU / SIDES)
	var out: float = _out(work, up + WINDOW.y * 0.5)
	var frame: Transform3D = Transform3D(turn, turn * Vector3(0.0, 0.0, out))
	var gap: Rect2 = Rect2(-WINDOW.x * 0.5, up, WINDOW.x, WINDOW.y)
	KitHamletJoinery.dressings(work, frame, gap, -0.06, 0.24, false)
	KitHamletJoinery.shut(
		work, frame, gap, KitHamletJoinery.PAINTS[work.shape % KitHamletJoinery.PAINTS.size()],
		false
	)
