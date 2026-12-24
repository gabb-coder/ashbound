class_name FarmWalls
extends Node3D
## The stone of Cold Acre over its solids: the house's walls, limewashed
## inside, with their quoins, lintels, hearth and chimney; the byre's, broken
## off; the yard's, dry, with a coping; and the gateposts.

const HOUSE: String = "House/Walls"
const BYRE: String = "Byre/Walls"
const YARD: String = "Yard/Walls"
## Where the wooden partition stands: the fire came no further west.
const PARTITION_X: float = 16.08
## Faces are cut into pieces of about this, m, so that soot can fade over them.
const PIECE: Vector2 = Vector2(0.6, 0.65)
## A wall top's stones: how long each is, m.
const COPING: Vector2 = Vector2(0.2, 0.42)
const GROUND: float = 0.0
const LIME: Color = Color(1.0, 0.97, 0.92)
const SMOKED: Color = Color(0.72, 0.68, 0.64)

@export var solids: Node3D
@export var stone: Material
@export var plaster: Material

var _plan: FarmPlan
var _out: FarmMesh = FarmMesh.new(11)
var _in: FarmMesh = FarmMesh.new(12)
var _yard: FarmMesh = FarmMesh.new(13)


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	_build_house()
	_build_byre()
	_build_yard()
	_out.place(self, "House", stone)
	_in.place(self, "Rooms", plaster)
	_yard.place(self, "Yard", stone)


## How sooted a wall of the house is: black over the bedroom, which had the
## fire, and worst up under its eaves; the kitchen only above the hearth.
static func soot_at(point: Vector3) -> float:
	var in_fire: float = smoothstep(PARTITION_X - 0.4, PARTITION_X + 0.9, point.x)
	var soot: float = in_fire * lerpf(0.02, 0.62, smoothstep(0.7, 3.4, point.y))
	var over_hearth: float = 1.0 - smoothstep(0.35, 1.0, absf(point.x - 12.3))
	if point.z > -5.6:
		soot = maxf(soot, over_hearth * 0.5 * smoothstep(0.7, 1.0, point.y) * (1.0 - smoothstep(1.4, 2.6, point.y)))
	return soot


func _build_house() -> void:
	for path: String in _plan.names(HOUSE):
		var title: String = path.get_file()
		if title.contains("Gable") or title in ["Hearth", "Chimney"]:
			continue
		var wall: AABB = _plan.box(path)
		_sides(wall, true)
		_out.ash = 0.8
		if wall.end.y > 2.5 and wall.end.x < PARTITION_X:
			continue
		_ragged_top(_out, wall, 0.05 if wall.end.y > 2.5 else 0.12)
	_gable("House/Walls/WestGableNorth", -11.5, -8.0, 0.0)
	_gable("House/Walls/EastGableNorth", -11.5, -8.0, 0.35)
	_gable("House/Walls/EastGableSouth", -4.5, -8.0, 0.35)
	_corners()
	_openings()
	_hearth()
	# What fell of the west wall lies under where it stood.
	for index: int in 26:
		var out: float = absf(_out.rng.randfn(0.0, 0.7))
		var size: Vector3 = Vector3(
			_out.rng.randf_range(0.16, 0.4), _out.rng.randf_range(0.1, 0.2), _out.rng.randf_range(0.14, 0.28)
		)
		var at: Vector3 = Vector3(7.75 - out, GROUND + size.y * 0.3, _out.rng.randf_range(-5.0, -3.6))
		_out.stone(at, size, _out.rng.randf() * TAU, 0.3)


## The four upright faces of a straight wall; `indoors`: those that look into
## a room are limewashed.
func _sides(wall: AABB, indoors: bool, by: FarmMesh = _out) -> void:
	var low: Vector3 = wall.position
	if low.y < GROUND:
		low.y = GROUND - 0.06
	var high: Vector3 = wall.end
	for face: int in 4:
		var a: Vector3
		var b: Vector3
		match face:
			0: a = Vector3(high.x, high.y, low.z); b = Vector3(low.x, high.y, low.z)
			1: a = Vector3(low.x, high.y, high.z); b = high
			2: a = Vector3(low.x, high.y, low.z); b = Vector3(low.x, high.y, high.z)
			3: a = high; b = Vector3(high.x, high.y, low.z)
		var middle: Vector3 = (a + b) * 0.5
		var is_outer: bool = (
			not indoors or middle.x < 8.01 or middle.x > 19.99 or middle.z < -11.49 or middle.z > -4.51
		)
		_face(by if is_outer else _in, a, b, low.y, not is_outer)


## One upright face from `a` to `b` (its top edge, left to right) down to
## `floor_y`.
func _face(by: FarmMesh, a: Vector3, b: Vector3, floor_y: float, is_room: bool) -> void:
	by.ash = 0.0
	var right: Vector3 = (b - a).normalized()
	var piece: Vector2 = PIECE if by != _yard else PIECE * 4.0
	var columns: int = maxi(roundi(a.distance_to(b) / piece.x), 1)
	var rows: int = maxi(roundi((a.y - floor_y) / piece.y), 1)
	for column: int in columns:
		var left_top: Vector3 = a.lerp(b, float(column) / columns)
		var right_top: Vector3 = a.lerp(b, float(column + 1) / columns)
		for row: int in rows:
			var top: float = lerpf(a.y, floor_y, float(row) / rows)
			var bottom: float = lerpf(a.y, floor_y, float(row + 1) / rows)
			_piece(by, left_top, right_top, Vector2(top, top), bottom, right, is_room)


## `tops`: how high it is at its left and right edge.
func _piece(
	by: FarmMesh, left: Vector3, to: Vector3, tops: Vector2, bottom: float, right: Vector3, is_room: bool
) -> void:
	var a: Vector3 = Vector3(left.x, tops.x, left.z)
	var b: Vector3 = Vector3(to.x, tops.y, to.z)
	var c: Vector3 = Vector3(to.x, bottom, to.z)
	var d: Vector3 = Vector3(left.x, bottom, left.z)
	by.tint = LIME.lerp(SMOKED, smoothstep(1.2, 2.9, (a.y + bottom) * 0.5)) if is_room else Color.WHITE
	var soot: Vector4 = Vector4(soot_at(a), soot_at(b), soot_at(c), soot_at(d))
	if by == _yard:
		soot = Vector4.ZERO
	by.quad(a, b, c, d, Vector2(left.dot(right), -a.y), soot, right)
	by.tint = Color.WHITE


## Broken off: stones of all sizes along the top of a wall, `rise` m up and
## down.
func _ragged_top(by: FarmMesh, wall: AABB, rise: float) -> void:
	var along_x: bool = wall.size.x > wall.size.z
	var length: float = maxf(wall.size.x, wall.size.z)
	var thick: float = minf(wall.size.x, wall.size.z)
	var done: float = 0.0
	while done < length - 0.05:
		var size: float = minf(by.rng.randf_range(0.22, 0.5), length - done)
		for half: int in 2:
			var tall: float = by.rng.randf_range(0.14, 0.24)
			var top: float = wall.end.y + by.rng.randf_range(-rise, rise)
			var along: float = done + size * 0.5
			var across: float = thick * (0.27 if half == 0 else 0.73)
			var at: Vector3 = wall.position + (
				Vector3(along, 0.0, across) if along_x else Vector3(across, 0.0, along)
			)
			var measure: Vector3 = (
				Vector3(size * 0.98, tall, thick * 0.5) if along_x else Vector3(thick * 0.5, tall, size * 0.98)
			)
			at.y = top - tall * 0.5
			by.burn = soot_at(at) if by == _out else by.burn
			by.stone(at, measure, by.rng.randf_range(-0.06, 0.06), 0.13)
			by.burn = 0.0
		done += size


## A gable's half, from the eaves at `from_z` up to `to_z`.
func _gable(path: String, from_z: float, to_z: float, coping: float) -> void:
	var at: Transform3D = _plan.frame(path)
	var middle_x: float = at.origin.x
	var half: float = _plan.size(path).x * 0.5
	var eaves: float = _plan.box("House/Walls/East").end.y
	var pitch: float = absf(at.basis.y.z / at.basis.y.y)
	var steps: int = 8
	for side: int in 2:
		var x: float = middle_x + (half if side == 1 else -half)
		var is_room: bool = (side == 1) == (middle_x < 14.0)
		var by: FarmMesh = _in if is_room else _out
		by.ash = 0.0
		# Seen from the west, south is to the right; from the east, north.
		var right: Vector3 = Vector3.BACK if side == 0 else Vector3.FORWARD
		for step: int in steps:
			var z0: float = lerpf(from_z, to_z, float(step) / steps)
			var z1: float = lerpf(from_z, to_z, float(step + 1) / steps)
			if (z1 - z0) * right.z < 0.0:
				var kept: float = z0
				z0 = z1
				z1 = kept
			var tops: Vector2 = Vector2(
				eaves + absf(z0 - from_z) * pitch, eaves + absf(z1 - from_z) * pitch
			)
			_piece(by, Vector3(x, 0.0, z0), Vector3(x, 0.0, z1), tops, eaves, right, is_room)
	_gable_edge(middle_x, half, from_z, to_z, eaves, pitch, coping)


## Slabs up the slope of a gable that stands free, and the ragged edge where
## one broke off half way.
func _gable_edge(
	x: float, half: float, from_z: float, to_z: float, eaves: float, pitch: float, coping: float
) -> void:
	var run: float = absf(to_z - from_z)
	var way: float = signf(to_z - from_z)
	_out.ash = 0.8
	if coping > 0.0:
		var lean: Basis = Basis(Vector3.RIGHT, -atan(pitch) * way)
		var count: int = 7
		for index: int in count:
			var along: float = (index + 0.5) / count * run
			var at: Vector3 = Vector3(x, eaves + along * pitch + 0.04, from_z + along * way)
			_out.burn = soot_at(at)
			_out.box(at, Vector3(half * 2.0 + 0.1, 0.1, run / count * 1.2), lean, 0.02)
		_out.burn = 0.0
		return
	var y: float = eaves
	while y < eaves + run * pitch:
		var tall: float = _out.rng.randf_range(0.17, 0.28)
		var deep: float = _out.rng.randf_range(0.2, 0.55)
		_out.stone(
			Vector3(x, y + tall * 0.5, to_z + way * (deep * 0.5 - 0.22)),
			Vector3(half * 2.0 + 0.02, tall * 0.98, deep), 0.0, 0.1,
		)
		y += tall


## Long and short stones up the corners of the house, and up the broken edge
## of the west wall.
func _corners() -> void:
	_out.ash = 0.5
	for corner: Vector2 in [Vector2(8, -11.5), Vector2(20, -11.5), Vector2(20, -4.5), Vector2(8, -4.5)]:
		var into: Vector2 = Vector2(14, -8) - corner
		var y: float = GROUND - 0.04
		var is_long: bool = false
		var most: float = 1.0 if corner == Vector2(8, -4.5) else 2.56
		while y < most:
			var tall: float = minf(_out.rng.randf_range(0.24, 0.33), most - y + 0.02)
			var long: Vector2 = Vector2(0.62, 0.34) if is_long else Vector2(0.34, 0.62)
			var at: Vector3 = Vector3(
				corner.x + signf(into.x) * (long.x * 0.5 - 0.018), y + tall * 0.5,
				corner.y + signf(into.y) * (long.y * 0.5 - 0.018)
			)
			_out.burn = soot_at(at) * 0.6
			_out.tint = Color.WHITE * _out.rng.randf_range(0.82, 1.0)
			_out.box(at, Vector3(long.x, tall - 0.012, long.y), Basis.IDENTITY, 0.007)
			is_long = not is_long
			y += tall
	_out.burn = 0.0
	_out.tint = Color.WHITE
	var broken: AABB = _plan.box("House/Walls/West")
	var height: float = 0.16
	while height < broken.end.y:
		var tall: float = _out.rng.randf_range(0.17, 0.3)
		var deep: float = _out.rng.randf_range(0.2, 0.45)
		_out.stone(
			Vector3(broken.get_center().x, height + tall * 0.5, broken.end.z - deep * 0.5 + _out.rng.randf_range(0.0, 0.07)),
			Vector3(broken.size.x + 0.03, tall * 0.98, deep), 0.0, 0.1,
		)
		height += tall


## Lintels and sills of dressed stone, and the worn step at each door.
func _openings() -> void:
	_out.ash = 0.7
	_out.tint = Color(0.95, 0.93, 0.9)
	var north: float = -11.5
	_out.box(Vector3(9.5, 2.25, north + 0.2), Vector3(1.5, 0.26, 0.44), Basis.IDENTITY, 0.01)
	_out.box(Vector3(12.95, 2.43, north + 0.2), Vector3(1.6, 0.24, 0.44), Basis.IDENTITY, 0.01)
	_out.box(Vector3(12.95, 1.265, north + 0.2), Vector3(1.4, 0.09, 0.54), Basis.IDENTITY, 0.006)
	_out.gloss = 0.35
	_out.box(Vector3(9.5, 0.05, north - 0.16), Vector3(1.24, 0.13, 0.5), Basis.IDENTITY, 0.012)
	_out.box(Vector3(9.5, 0.06, north + 0.22), Vector3(1.02, 0.135, 0.47), Basis.IDENTITY, 0.004)
	_out.box(Vector3(8.2, 0.06, -6.0), Vector3(0.44, 0.135, 1.5), Basis.IDENTITY, 0.006)
	_out.gloss = 0.0
	_out.tint = Color.WHITE


## The hearth stands out from the south wall of the kitchen, under a beam;
## its chimney climbs the wall outside.
func _hearth() -> void:
	var breast: AABB = _plan.box("House/Walls/Hearth")
	var front: float = breast.position.z
	var left: float = breast.end.x
	var right: float = breast.position.x
	var jamb: float = 0.34
	var top: float = 1.12
	# Seen from the room, east is to the left.
	var edge: Callable = func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	_face(_in, edge.call(left, breast.end.y, front), edge.call(right, breast.end.y, front), top + 0.16, true)
	_face(_in, edge.call(left, breast.end.y, breast.end.z), edge.call(left, breast.end.y, front), 0.1, true)
	_face(_in, edge.call(right, breast.end.y, front), edge.call(right, breast.end.y, breast.end.z), 0.1, true)
	_out.ash = 0.0
	_out.tint = Color(0.8, 0.76, 0.72)
	for side: float in [left - jamb * 0.5, right + jamb * 0.5]:
		var y: float = 0.12
		while y < top:
			_out.box(
				Vector3(side, y + 0.125, front + 0.19), Vector3(jamb + 0.02, 0.24, 0.42), Basis.IDENTITY, 0.008
			)
			y += 0.25
	# The back and sides of the fire's place are black.
	_out.burn = 0.95
	var deep: float = breast.end.z + 0.02
	_out.quad(Vector3(left, top + 0.2, deep), Vector3(right, top + 0.2, deep), Vector3(right, 0.1, deep), Vector3(left, 0.1, deep))
	_out.burn = 0.55
	_out.box(Vector3(12.3, 0.135, front + 0.1), Vector3(1.9, 0.05, 0.75), Basis.IDENTITY, 0.004)
	_out.burn = 0.0
	_out.tint = Color.WHITE
	var stack: AABB = _plan.box("House/Walls/Chimney")
	_sides(stack, false)
	_out.ash = 0.9
	var crown: Vector3 = Vector3(12.3, stack.end.y, stack.get_center().z)
	_out.burn = 0.25
	_out.box(crown + Vector3.UP * 0.03, Vector3(1.28, 0.12, 0.68), Basis.IDENTITY, 0.012)
	_out.burn = 0.5
	for side: float in [-0.27, 0.27]:
		_out.turned(crown + Vector3(side, 0.09, 0.0), [
			Vector2(0.06, 0.02), Vector2(0.11, 0.38), Vector2(0.15, 0.38), Vector2(0.13, 0.3), Vector2(0.16, 0.0),
		], 9)
	_out.burn = 0.0


func _build_byre() -> void:
	for path: String in _plan.names(BYRE):
		var wall: AABB = _plan.box(path)
		_sides(wall, false, _yard)
		_yard.ash = 0.9
		_yard.burn = 0.3
		_ragged_top(_yard, wall, 0.13)
		_yard.burn = 0.0


## Dry stone, with a coping of stones on edge; some have been pushed off.
func _build_yard() -> void:
	for path: String in _plan.names(YARD):
		var wall: AABB = _plan.box(path)
		var cap: float = 0.2
		var body: AABB = AABB(wall.position, wall.size - Vector3(0.0, cap, 0.0))
		_sides(body, false, _yard)
		var along_x: bool = wall.size.x > wall.size.z
		var length: float = maxf(wall.size.x, wall.size.z)
		var done: float = 0.0
		while done < length - 0.1:
			var size: float = _yard.rng.randf_range(COPING.x, COPING.y)
			var along: float = done + size * 0.5
			done += size
			var at: Vector3 = wall.position + (
				Vector3(along, 0.0, wall.size.z * 0.5) if along_x else Vector3(wall.size.x * 0.5, 0.0, along)
			)
			var tall: float = cap * _yard.rng.randf_range(0.85, 1.25)
			at.y = body.end.y + tall * 0.5 - 0.02
			var measure: Vector3 = Vector3(size * 0.94, tall, 0.44) if along_x else Vector3(0.44, tall, size * 0.94)
			_yard.ash = 0.75
			if _yard.rng.randf() < 0.07:
				# It lies at the foot of the wall, on the outer side.
				at.y = GROUND + 0.05
				at += (Vector3.BACK if along_x else Vector3.LEFT) * _yard.rng.randf_range(0.35, 0.7)
				measure = Vector3(measure.x, 0.2, measure.z)
			_yard.stone(at, measure, _yard.rng.randf_range(-0.09, 0.09), 0.16)
	for path: String in _plan.names("Gateposts/Posts"):
		var post: AABB = _plan.box(path)
		_yard.ash = 0.8
		_yard.box(
			post.get_center(), post.size, Basis.from_euler(Vector3(0.02, 0.6, -0.03)), 0.025
		)
