class_name FarmMasonry
extends RefCounted
## Lays Cold Acre's stone over its solids: the faces of a wall, and the loose
## stones along a top that has broken off.

## Where the wooden partition stands: the fire came no further west.
const PARTITION_X: float = 16.08
## Faces are cut into pieces of about this, m, so that soot can fade over them.
const PIECE: Vector2 = Vector2(0.6, 0.65)
const GROUND: float = 0.0
const LIME: Color = Color(1.0, 0.97, 0.92)
const SMOKED: Color = Color(0.72, 0.68, 0.64)

## Bare stone, and what looks into a room and is limewashed (null: none is).
var out: FarmMesh
var room: FarmMesh


func _init(bare: FarmMesh, limewashed: FarmMesh = null) -> void:
	out = bare
	room = limewashed


## How sooted a wall of the house is: black over the bedroom, which had the
## fire, and worst up under its eaves; the kitchen only above the hearth.
static func soot_at(point: Vector3) -> float:
	var in_fire: float = smoothstep(PARTITION_X - 0.4, PARTITION_X + 0.9, point.x)
	var soot: float = in_fire * lerpf(0.02, 0.62, smoothstep(0.7, 3.4, point.y))
	var over_hearth: float = 1.0 - smoothstep(0.35, 1.0, absf(point.x - 12.3))
	if point.z > -5.6:
		soot = maxf(soot, over_hearth * 0.5 * smoothstep(0.7, 1.0, point.y) * (1.0 - smoothstep(1.4, 2.6, point.y)))
	return soot


## The four upright faces of a straight wall; `indoors`: those that look into
## a room are limewashed.
func sides(wall: AABB, indoors: bool) -> void:
	var low: Vector3 = wall.position
	if low.y < GROUND:
		low.y = GROUND - 0.06
	var high: Vector3 = wall.end
	for facing: int in 4:
		var a: Vector3
		var b: Vector3
		match facing:
			0: a = Vector3(high.x, high.y, low.z); b = Vector3(low.x, high.y, low.z)
			1: a = Vector3(low.x, high.y, high.z); b = high
			2: a = Vector3(low.x, high.y, low.z); b = Vector3(low.x, high.y, high.z)
			3: a = high; b = Vector3(high.x, high.y, low.z)
		var middle: Vector3 = (a + b) * 0.5
		var is_outer: bool = (
			not indoors or middle.x < 8.01 or middle.x > 19.99 or middle.z < -11.49 or middle.z > -4.51
		)
		face(out if is_outer else room, a, b, low.y, not is_outer)


## One upright face from `a` to `b` (its top edge, left to right) down to
## `floor_y`.
func face(by: FarmMesh, a: Vector3, b: Vector3, floor_y: float, is_room: bool) -> void:
	by.ash = 0.0
	var right: Vector3 = (b - a).normalized()
	var size: Vector2 = PIECE if room != null else PIECE * 4.0
	var columns: int = maxi(roundi(a.distance_to(b) / size.x), 1)
	var rows: int = maxi(roundi((a.y - floor_y) / size.y), 1)
	for column: int in columns:
		var left_top: Vector3 = a.lerp(b, float(column) / columns)
		var right_top: Vector3 = a.lerp(b, float(column + 1) / columns)
		for row: int in rows:
			var top: float = lerpf(a.y, floor_y, float(row) / rows)
			var bottom: float = lerpf(a.y, floor_y, float(row + 1) / rows)
			piece_of(by, left_top, right_top, Vector2(top, top), bottom, right, is_room)


## `tops`: how high it is at its left and right edge.
func piece_of(
	by: FarmMesh, left: Vector3, to: Vector3, tops: Vector2, bottom: float, right: Vector3, is_room: bool
) -> void:
	var a: Vector3 = Vector3(left.x, tops.x, left.z)
	var b: Vector3 = Vector3(to.x, tops.y, to.z)
	var c: Vector3 = Vector3(to.x, bottom, to.z)
	var d: Vector3 = Vector3(left.x, bottom, left.z)
	by.tint = LIME.lerp(SMOKED, smoothstep(1.2, 2.9, (a.y + bottom) * 0.5)) if is_room else Color.WHITE
	var soot: Vector4 = Vector4(soot_at(a), soot_at(b), soot_at(c), soot_at(d))
	if room == null:
		soot = Vector4.ZERO
	by.quad(a, b, c, d, Vector2(left.dot(right), -a.y), soot, right)
	by.tint = Color.WHITE


## Broken off: stones of all sizes along the top of a wall, `rise` m up and
## down.
func ragged_top(wall: AABB, rise: float) -> void:
	var along_x: bool = wall.size.x > wall.size.z
	var length: float = maxf(wall.size.x, wall.size.z)
	var thick: float = minf(wall.size.x, wall.size.z)
	var done: float = 0.0
	while done < length - 0.05:
		var size: float = minf(out.rng.randf_range(0.22, 0.5), length - done)
		for half: int in 2:
			var tall: float = out.rng.randf_range(0.14, 0.24)
			var top: float = wall.end.y + out.rng.randf_range(-rise, rise)
			var along: float = done + size * 0.5
			var across: float = thick * (0.27 if half == 0 else 0.73)
			var at: Vector3 = wall.position + (
				Vector3(along, 0.0, across) if along_x else Vector3(across, 0.0, along)
			)
			var measure: Vector3 = (
				Vector3(size * 0.98, tall, thick * 0.5) if along_x else Vector3(thick * 0.5, tall, size * 0.98)
			)
			at.y = top - tall * 0.5
			if room != null:
				out.burn = soot_at(at)
			out.stone(at, measure, out.rng.randf_range(-0.06, 0.06), 0.13)
		done += size
