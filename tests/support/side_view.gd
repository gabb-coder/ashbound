extends RefCounted
## What something covers seen level from its side, in dots of the screen as large
## as they are where it is seen from: how well one mesh stands for another.

## Side of a dot, m: one at the 400 m from which a place is a few shapes; and
## halved so many times to see how much of one is covered.
const DOT: float = 0.6
const HALVED: int = 2
const WAYS: int = 4
## A gap is one if in so many dots each way the sky is seen, and is closed if
## there is hardly any sky in them any more.
const GAP: int = 3
const OPEN: float = 0.12
const CLOSED: float = 0.88

## Three corners for each triangle.
var _points: PackedVector3Array = PackedVector3Array()
var _box: AABB = AABB()


func _init(surfaces: Array[Array]) -> void:
	for surface: Array in surfaces:
		var corners: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		for index: int in surface[Mesh.ARRAY_INDEX] as PackedInt32Array:
			_points.append(corners[index])
	if _points.is_empty():
		return
	_box = AABB(_points[0], Vector3.ZERO)
	for point: Vector3 in _points:
		_box = _box.expand(point)


func top() -> float:
	return _box.end.y


## How high `other` is and how much of what this covers it does too, how much it
## covers besides, all as shares of this, and how many m2 of the gaps in this it
## closes. The worst of all sides.
func held_against(other: RefCounted) -> Vector4:
	var told: Vector4 = Vector4(other.top() / maxf(top(), 0.001), 1.0, 0.0, 0.0)
	var radius: float = maxf(_radius(), other._radius()) + DOT
	var size: Vector2i = Vector2i(
		ceili(radius * 2.0 / DOT), ceili(maxf(top(), other.top()) / DOT) + 1
	)
	for way: int in WAYS:
		var turn: Basis = Basis(Vector3.UP, way * PI / WAYS)
		var was: PackedFloat32Array = _covered(turn, radius, size)
		var now: PackedFloat32Array = other._covered(turn, radius, size)
		var all: float = 0.0
		var kept: float = 0.0
		var added: float = 0.0
		for dot: int in was.size():
			all += was[dot]
			kept += minf(was[dot], now[dot])
			added += maxf(now[dot] - was[dot], 0.0)
		told.y = minf(told.y, kept / maxf(all, 0.001))
		told.z = maxf(told.z, added / maxf(all, 0.001))
		told.w = maxf(told.w, _closed(was, now, size))
	return told


func _radius() -> float:
	return Vector2(
		maxf(absf(_box.position.x), absf(_box.end.x)), maxf(absf(_box.position.z), absf(_box.end.z))
	).length()


## How much of each dot over the ground it covers, row by row from below.
func _covered(turn: Basis, radius: float, size: Vector2i) -> PackedFloat32Array:
	var fine: int = 1 << HALVED
	var picture: Image = Image.create(size.x * fine, size.y * fine, false, Image.FORMAT_RF)
	var scale: float = fine / DOT
	var there: PackedVector3Array = Transform3D(
		turn.inverse().scaled(Vector3(scale, scale, 1.0)), Vector3(radius * scale, 0.0, 0.0)
	) * _points
	for first: int in range(0, there.size(), 3):
		_fill(picture, there[first], there[first + 1], there[first + 2])
	for halved: int in HALVED:
		picture.shrink_x2()
	return picture.get_data().to_float32_array()


static func _fill(picture: Image, a: Vector3, b: Vector3, c: Vector3) -> void:
	var low: int = maxi(ceili(minf(a.y, minf(b.y, c.y)) - 0.5), 0)
	var high: int = mini(ceili(maxf(a.y, maxf(b.y, c.y)) - 0.5), picture.get_height())
	if low >= high:
		return
	var corners: PackedVector3Array = [a, b, c, a]
	for row: int in range(low, high):
		var from: float = INF
		var to: float = -INF
		for index: int in 3:
			var one: Vector3 = corners[index]
			var next: Vector3 = corners[index + 1]
			if (one.y <= row + 0.5) != (next.y <= row + 0.5):
				var x: float = lerpf(one.x, next.x, (row + 0.5 - one.y) / (next.y - one.y))
				from = minf(from, x)
				to = maxf(to, x)
		var first: int = ceili(from - 0.5)
		var wide: int = ceili(to - 0.5) - first
		if wide > 0:
			picture.fill_rect(Rect2i(first, row, wide, 1), Color.WHITE)


## The gaps of `was` that are closed `now`, m2.
static func _closed(was: PackedFloat32Array, now: PackedFloat32Array, size: Vector2i) -> float:
	var closed: Dictionary[int, bool] = {}
	for y: int in size.y - GAP + 1:
		for x: int in size.x - GAP + 1:
			var dots: Array[int] = []
			for index: int in GAP * GAP:
				dots.append((y + index / GAP) * size.x + x + index % GAP)
			if dots.all(func(dot: int) -> bool: return was[dot] < OPEN and now[dot] > CLOSED):
				for dot: int in dots:
					closed[dot] = true
	return closed.size() * DOT * DOT
