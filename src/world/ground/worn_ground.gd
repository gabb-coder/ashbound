class_name WornGround
extends RefCounted
## The worn ways of one world as straight pieces, for the shader that draws
## them (ash_surface.gdshaderinc) and for whatever should keep off them.
## All places are canonical x and z, m.

const PIECES: StringName = &"ways"
const WEAR: StringName = &"way_wear"
const COUNT: StringName = &"way_count"
## As many pieces as the shader has room for in one tile.
const MOST: int = 64
## Furthest from its line that a way shows, m: WAY_REACH of the shader.
const REACH: float = 4.0
## Bits of a step that are always worth a piece, m: shorter ones are left out.
const SHORTEST: float = 0.01

## The two ends of each piece, and how worn it is at them, 0 to 1.
var pieces: PackedVector4Array = PackedVector4Array()
var wear: PackedVector2Array = PackedVector2Array()


## Adds the line through `points`, worn `wear_start` at its first and
## `wear_end` at its last, and evenly in between.
func add_line(points: PackedVector2Array, wear_start: float, wear_end: float) -> void:
	var length: float = 0.0
	for index: int in range(1, points.size()):
		length += points[index - 1].distance_to(points[index])
	var gone: float = 0.0
	for index: int in range(1, points.size()):
		var from: Vector2 = points[index - 1]
		var to: Vector2 = points[index]
		var run: float = from.distance_to(to)
		if run < SHORTEST:
			continue
		pieces.append(Vector4(from.x, from.y, to.x, to.y))
		wear.append(Vector2(
			lerpf(wear_start, wear_end, gone / length),
			lerpf(wear_start, wear_end, (gone + run) / length)
		))
		gone += run


## Those pieces that show anywhere in `area`, in the same order.
func touching(area: Rect2) -> WornGround:
	var some: WornGround = WornGround.new()
	var seen: Rect2 = area.grow(REACH)
	for index: int in pieces.size():
		var from: Vector2 = Vector2(pieces[index].x, pieces[index].y)
		var to: Vector2 = Vector2(pieces[index].z, pieces[index].w)
		if _crosses(from, to, seen):
			some.pieces.append(pieces[index])
			some.wear.append(wear[index])
	return some


## How far (x, z) is from the middle of the nearest way, m; INF without any.
func distance_to(x: float, z: float) -> float:
	var at: Vector2 = Vector2(x, z)
	var least: float = INF
	for piece: Vector4 in pieces:
		var from: Vector2 = Vector2(piece.x, piece.y)
		var run: Vector2 = Vector2(piece.z, piece.w) - from
		var along: float = clampf((at - from).dot(run) / run.dot(run), 0.0, 1.0)
		least = minf(least, (at - from - run * along).length_squared())
	return sqrt(least)


## Has `material` draw the ways that show in `area`.
func show_on(material: ShaderMaterial, area: Rect2) -> void:
	var here: WornGround = touching(area)
	var count: int = here.pieces.size()
	if count > MOST:
		push_warning("%d of %d pieces of worn ways are not drawn in %s" % [count - MOST, count, area])
	# Most ground has none, and never had.
	if count == 0 and not material.get_shader_parameter(COUNT):
		return
	here.pieces.resize(MOST)
	here.wear.resize(MOST)
	material.set_shader_parameter(PIECES, here.pieces)
	material.set_shader_parameter(WEAR, here.wear)
	material.set_shader_parameter(COUNT, mini(count, MOST))


## Whether the straight line between the two points enters `area`.
static func _crosses(from: Vector2, to: Vector2, area: Rect2) -> bool:
	var enters: float = 0.0
	var leaves: float = 1.0
	for axis: int in 2:
		var run: float = to[axis] - from[axis]
		var low: float = area.position[axis] - from[axis]
		var high: float = area.end[axis] - from[axis]
		if absf(run) < SHORTEST:
			if low > 0.0 or high < 0.0:
				return false
			continue
		enters = maxf(enters, minf(low / run, high / run))
		leaves = minf(leaves, maxf(low / run, high / run))
	return enters <= leaves
