class_name KitShapes
extends RefCounted
## The boxes a KitMesh is written with, made once: a sawn one, a worn one and
## some that are no more than hewn. Whole arrays are kept rather than corners,
## since moving one takes the engine as long as a single corner takes a script.

const HEWN_SHAPES: int = 8
const SHAPES: int = KitMesh.Cut.HEWN + HEWN_SHAPES * 2
## From this length on, m, a hewn stone is of a second set of such shapes,
## which stray by half as much: a boulder's corner is no further out, in
## metres, than a cobble's.
const LARGE_FROM: float = 0.5
const LARGE_STRAY: float = 0.06
## How far a corner of a unit box strays, and how much of its neighbours'
## directions each corner's light takes on (0 = flat faces), by Cut.
const STRAY: PackedFloat32Array = [0.0, 0.012, 0.13]
const ROUNDNESS: PackedFloat32Array = [0.0, 0.16, 0.42]
## The faces of a box by their corners (bit 0 x, bit 1 y, bit 2 z), top left,
## top right, bottom right, bottom left as seen from outside: the top, the
## four sides and, last, the bottom, which most stones can do without.
const FACES: Array[Array] = [
	[2, 3, 7, 6], [7, 3, 1, 5], [2, 6, 4, 0], [6, 7, 5, 4], [3, 2, 0, 1], [4, 5, 1, 0],
]
const RIGHTS: Array[Vector3] = [
	Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.RIGHT,
]
const CORNERS: int = 4
const SIDES_AND_TOP: int = 5
const SIX: int = 6
## More faces than most modules have; the list grows where one has more.
const MANY_FACES: int = 1024
## The corners of a face on the photo, in the order FACES has them.
const SQUARE: PackedVector2Array = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]

## Boxes without their bottoms first, then whole ones: by shape, and by shape
## again from SHAPES on.
static var points: Array[PackedVector3Array] = []
static var facings: Array[PackedVector3Array] = []
## The way each corner's face runs, for an open box and for a whole one.
static var along: Array[PackedVector3Array] = []
## The indices of one face after another, by how far the first corner is from
## a multiple of four: a box takes its piece out of the middle.
static var _faces: Array[PackedInt32Array] = [
	PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array(),
]


## Has to be called once before anything else here.
static func ready() -> void:
	if points.is_empty():
		_make_shapes()


## Which shape a box of that `size` is, one of those that `rng` picks from.
static func pick(cut: int, size: Vector3, is_closed: bool, rng: RandomNumberGenerator) -> int:
	var shape: int = cut
	if cut == KitMesh.Cut.HEWN:
		shape += rng.randi() % HEWN_SHAPES
		if size[size.max_axis_index()] > LARGE_FROM:
			shape += HEWN_SHAPES
	return shape + SHAPES if is_closed else shape


## Where the corners of a face lie on the photo.
static func on_photo(from: Vector2, span: Vector2) -> PackedVector2Array:
	return Transform2D(Vector2(span.x, 0.0), Vector2(0.0, span.y), from) * SQUARE


## The indices of `count` faces whose corners begin at `first`.
static func faces_from(first: int, count: int) -> PackedInt32Array:
	var list: int = first % CORNERS
	var begin: int = first / CORNERS
	if _faces[list].size() < (begin + count) * SIX:
		_make_faces(list, maxi(begin + count, _faces[list].size() / SIX * 2))
	return _faces[list].slice(begin * SIX, (begin + count) * SIX)


static func _make_faces(list: int, count: int) -> void:
	var made: PackedInt32Array = _faces[list]
	for face: int in range(made.size() / SIX, count):
		var a: int = list + face * CORNERS
		made.append_array([a, a + 1, a + 2, a, a + 2, a + 3])
	_faces[list] = made


static func _make_shapes() -> void:
	var by: RandomNumberGenerator = RandomNumberGenerator.new()
	by.seed = 7
	for shape: int in SHAPES:
		var cut: int = mini(shape, KitMesh.Cut.HEWN)
		var stray: float = STRAY[cut] if shape < KitMesh.Cut.HEWN + HEWN_SHAPES else LARGE_STRAY
		var corners: PackedVector3Array = PackedVector3Array()
		for index: int in 8:
			var corner: Vector3 = Vector3(
				index & 1, index >> 1 & 1, index >> 2 & 1
			) - Vector3.ONE * 0.5
			corners.append(
				corner + Vector3(
					by.randf_range(-1.0, 1.0), by.randf_range(-1.0, 1.0), by.randf_range(-1.0, 1.0)
				) * stray
			)
		var places: PackedVector3Array = PackedVector3Array()
		var ways_out: PackedVector3Array = PackedVector3Array()
		for face: Array in FACES:
			var right: Vector3 = corners[face[1]] - corners[face[0]]
			var down: Vector3 = corners[face[3]] - corners[face[0]]
			var normal: Vector3 = down.cross(right).normalized()
			for index: int in face:
				places.append(corners[index])
				ways_out.append(
					normal.lerp(corners[index].normalized(), ROUNDNESS[cut]).normalized()
				)
		points.append(places)
		facings.append(ways_out)
	var ways: PackedVector3Array = PackedVector3Array()
	for right: Vector3 in RIGHTS:
		for corner: int in CORNERS:
			ways.append(right)
	var open: int = SIDES_AND_TOP * CORNERS
	along = [ways.slice(0, open), ways]
	points = _open_first(points, open)
	facings = _open_first(facings, open)
	for list: int in CORNERS:
		_make_faces(list, MANY_FACES)


## The shapes without their last face, and after them all of them whole.
static func _open_first(whole: Array[PackedVector3Array], open: int) -> Array[PackedVector3Array]:
	var both: Array[PackedVector3Array] = []
	for shape: PackedVector3Array in whole:
		both.append(shape.slice(0, open))
	both.append_array(whole)
	return both
