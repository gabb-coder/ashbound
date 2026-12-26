class_name YardKeepClear
extends RefCounted
## Where nothing solid may stand in the yard, and what for. Canonical, x and
## z, m. Free roam and the story share every solid of it, so both add to this.

## Round each point: what for, how far, the points.
const DISCS: Array = [
	["a vent: lids are set and packed there", 3.0, [
		Vector2(6.5, -17), Vector2(-7, -20), Vector2(15, -3), Vector2(-15, 3), Vector2(1, 11),
		Vector2(-20, -38), Vector2(24, -44),
	]],
	["a Standing Man", 3.0, [Vector2(0, -10), Vector2(4, -20), Vector2(-4, -28)]],
	["a den", 8.0, [Vector2(0, -86), Vector2(52, 34)]],
	["a camera of the pictures", 1.5, [
		Vector2(18, -24), Vector2(-22, -40), Vector2(20, 14), Vector2(3, 19.8), Vector2(6, -2),
		Vector2(2, -7.8), Vector2(-2.4, -11.8),
	]],
	["a den of the crowded smoke", 3.0, [
		Vector2(30, -40), Vector2(-30, -40), Vector2(40, -12), Vector2(-40, -12), Vector2(0, -60),
		Vector2(20, -70), Vector2(-20, -70), Vector2(45, -45), Vector2(-45, -45), Vector2(0, -30),
		Vector2(2, -20), Vector2(5, -14),
	]],
	["where the pack tests stand players", 1.0, [
		Vector2(-6, -19), Vector2(-10, -18), Vector2(-5, -24), Vector2(-9, -22),
		Vector2(2, 12), Vector2(-2, 13), Vector2(3, 7), Vector2(-1, 9),
		Vector2(-19, -37), Vector2(-23, -36), Vector2(-18, -42), Vector2(-22, -40),
	]],
	["where one keeps watch by the arch", 1.5, [Vector2(-8, -75)]],
	["a wake spot", 1.5, [
		Vector2(0, 0), Vector2(2, 0), Vector2(4, 0), Vector2(6, 0), Vector2(8, 0), Vector2(10, 0),
		Vector2(12, 0), Vector2(14, 0),
	]],
]
## Within each: what for, x and z of its corner, its size.
const BOXES: Array = [
	["the lane through the arch", Rect2(-13, -96, 26, 46)],
	["the way round the Wall", Rect2(-8, -29.5, 16, 5)],
	["where players start", Rect2(-4, -1, 12, 12)],
	["the course", Rect2(-13.5, -18, 24, 15)],
	["the road out to the east", Rect2(118, 14, 22, 12)],
	["the smoke of the holds", Rect2(-16, 82, 26, 22)],
	["the walk in", Rect2(-14, 24, 28, 80)],
	["the sledge", Rect2(-2, 6, 14, 14)],
]
## To either side of each line: what for, how far, its points.
const WAYS: Array = [
	["the way in from the east den", 4.0, [Vector2(52, 34), Vector2(39, 20), Vector2(13, -7)]],
	["the way in from the north den", 4.0, [Vector2(0, -86), Vector2(8.75, -24.5)]],
	["the way in from the north den", 4.0, [Vector2(0, -86), Vector2(-8.75, -24.5)]],
	["the way in from the south", 14.0, [Vector2(0, 24), Vector2(0, 128)]],
	["the walk home", 4.0, [
		Vector2(121.6, -191.6), Vector2(80, -150), Vector2(0, -92), Vector2(0, -50),
	]],
	["to Corrie", 1.5, [Vector2(3, 3), Vector2(0, -10)]],
	["Peg is seen to fall", 2.0, [Vector2(-20, -38), Vector2(-4, -28)]],
	["the way out to the west", 5.0, [Vector2(-90, 0), Vector2(-128, 0)]],
	["the way out to the north-west", 5.0, [Vector2(-80, -140), Vector2(-120, -180)]],
	["the way out to the north-east", 5.0, [Vector2(80, -145), Vector2(120, -165)]],
]
const CORNERS: int = 24


## Everything above as [what for, its outline seen from above].
static func areas() -> Array[Array]:
	var all: Array[Array] = []
	for entry: Array in DISCS:
		for point: Vector2 in entry[2]:
			var circle: PackedVector2Array = PackedVector2Array()
			for corner: int in CORNERS:
				circle.append(point + Vector2.from_angle(TAU * corner / CORNERS) * entry[1])
			all.append([entry[0], circle])
	for entry: Array in BOXES:
		var box: Rect2 = entry[1]
		all.append([entry[0], PackedVector2Array([
			box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y),
		])])
	for entry: Array in WAYS:
		all.append([entry[0], strip(PackedVector2Array(entry[2]), entry[1])])
	return all


## The outline of all that lies within `half` m of the line `points`.
static func strip(points: PackedVector2Array, half: float) -> PackedVector2Array:
	return Geometry2D.offset_polyline(points, half, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)[0]
