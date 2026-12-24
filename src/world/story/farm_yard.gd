class_name FarmYard
extends Node3D
## The yard at Cold Acre that cannot be crossed quietly: broken tiles all over
## it, thickest under the byre's roof, which has slid down whole into it, and
## pushed aside where somebody was dragged through. And the byre's timbers.

const GROUND: String = "Yard/Tiles/Ground"
const SLID: String = "Byre/Roof/SlidDown"
## The drag marks run through here (farm frame, x and z).
const DRAG_FROM: Vector2 = Vector2(-12.0, -6.0)
const DRAG_TO: Vector2 = Vector2(22.0, 28.0)
const TILE: Vector2 = Vector2(0.24, 0.31)

@export var solids: Node3D
@export var shards: Material
@export var tile: Material
@export var timber: Material
## Loose pieces lying about on the rest.
@export var pieces: int = 640
## Kept clear of them: along the drag marks to either side, and round the
## coat, m.
@export var drag_half_width: float = 0.42
@export var coat_radius: float = 0.75
## Pieces are drawn no further than this, m.
@export var pieces_seen_to: float = 41.0

var _plan: FarmPlan


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	_lay_ground()
	_strew_pieces()
	var tiles: FarmMesh = FarmMesh.new(52)
	var wood: FarmMesh = FarmMesh.new(53)
	_slide_roof(tiles, wood)
	_build_byre(wood)
	tiles.place(self, "SlidTiles", tile)
	wood.place(self, "ByreTimber", timber)


## How far `at` is from the drag marks, m.
static func from_drag(at: Vector2) -> float:
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, DRAG_FROM, DRAG_TO))


## The trodden mass of them, thinning out into ash at its edges and along
## the drag.
func _lay_ground() -> void:
	var room: AABB = _plan.box(GROUND)
	var ground: FarmMesh = FarmMesh.new(51)
	var columns: int = 40
	var lines: int = 24
	var over: float = 0.7
	var rows: Array[PackedVector3Array] = []
	var buried: PackedFloat32Array = PackedFloat32Array()
	for line: int in lines + 1:
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in columns + 1:
			var x: float = lerpf(room.position.x - over, room.end.x + over, float(column) / columns)
			var z: float = lerpf(room.position.z - over, room.end.z + over, float(line) / lines)
			var inside: float = minf(
				minf(x - room.position.x, room.end.x - x), minf(z - room.position.z, room.end.z - z)
			)
			var edge: float = smoothstep(-over, 0.5, inside + 0.35 * sin(x * 1.9) + 0.3 * sin(z * 2.3 + x))
			row.append(Vector3(x, lerpf(-0.05, room.end.y + 0.004, smoothstep(0.0, 0.5, edge)), z))
			var swept: float = 1.0 - smoothstep(0.15, 0.6, from_drag(Vector2(x, z)))
			buried.append(maxf(1.0 - edge, swept * 0.7) + 0.27)
		rows.append(row)
	ground.skin(rows)
	ground.set_ash(buried)
	ground.place(self, "Ground", shards).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One mesh, a broken half of a tile with its curl, many times.
func _strew_pieces() -> void:
	var room: AABB = _plan.box(GROUND)
	var piece: FarmMesh = FarmMesh.new(54)
	piece.ash = 0.35
	var outline: PackedVector2Array = [
		Vector2(-0.12, -0.1), Vector2(0.09, -0.12), Vector2(0.13, 0.04), Vector2(-0.08, 0.12),
	]
	_shard(piece, outline)
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = piece.commit(tile)
	var rng: RandomNumberGenerator = piece.rng
	var slid: Vector3 = _plan.frame(SLID).origin
	var places: Array[Transform3D] = []
	var tones: PackedColorArray = PackedColorArray()
	while places.size() < pieces:
		var at: Vector2 = Vector2(
			rng.randf_range(room.position.x + 0.3, room.end.x - 0.2), rng.randf_range(room.position.z + 0.6, room.end.z - 0.3)
		)
		# Most lie toward the byre, below its slid roof thickest of all.
		var near: float = 1.0 - smoothstep(1.0, 11.0, Vector2((at.x - slid.x) * 0.55, at.y - slid.z).length())
		if rng.randf() > 0.3 + 0.7 * near:
			continue
		var aside: float = from_drag(at)
		if aside < drag_half_width or at.distance_to(DRAG_FROM) < coat_radius:
			continue
		var size: float = rng.randf_range(0.45, 1.15)
		var lean: float = rng.randfn(0.0, 0.14) if rng.randf() < 0.85 else rng.randf_range(0.5, 1.2)
		var turn: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, lean)
		turn = turn * Basis(Vector3.BACK, rng.randfn(0.0, 0.12))
		if rng.randf() < 0.4:
			turn = turn * Basis(Vector3.BACK, PI)
		var y: float = room.end.y + 0.012 + absf(sin(lean)) * 0.1 * size
		places.append(Transform3D(turn * Basis.from_scale(Vector3(size, 1.0, size * rng.randf_range(0.7, 1.1))), Vector3(at.x, y, at.y)))
		var tone: float = rng.randf_range(0.55, 1.0)
		tones.append(Color(tone, tone * rng.randf_range(0.9, 1.0), tone * rng.randf_range(0.86, 1.0), 0.55 if rng.randf() < 0.14 else 0.0))
	many.instance_count = places.size()
	for index: int in places.size():
		many.set_instance_transform(index, places[index])
		many.set_instance_color(index, tones[index])
	var strewn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	strewn.name = "Pieces"
	strewn.multimesh = many
	FarmMesh.end_at(strewn, pieces_seen_to)
	add_child(strewn)


## 14 mm thick, arched across.
func _shard(by: FarmMesh, outline: PackedVector2Array) -> void:
	var thick: Vector3 = Vector3.UP * 0.014
	by.burn = 1.0
	var points: PackedVector3Array = PackedVector3Array()
	for corner: Vector2 in outline:
		points.append(Vector3(corner.x, 0.02 - corner.x * corner.x * 1.6, corner.y))
	by.quad(points[0], points[1], points[2], points[3])
	by.quad(points[1] - thick, points[0] - thick, points[3] - thick, points[2] - thick)
	for index: int in points.size():
		var a: Vector3 = points[index]
		var b: Vector3 = points[(index + 1) % points.size()]
		by.quad(b, a, a - thick, b - thick, Vector2(0.3 * index, 0.5))


## The byre's roof as it lies against its south wall: tiles still on their
## laths, and the laths' burnt ends.
func _slide_roof(tiles: FarmMesh, wood: FarmMesh) -> void:
	var at: Transform3D = _plan.frame(SLID)
	var size: Vector3 = _plan.size(SLID)
	var out: Vector3 = at.basis.y
	var down: Vector3 = at.basis.z if at.basis.z.y < 0.0 else -at.basis.z
	var right: Vector3 = Vector3.RIGHT
	if out.y < 0.0:
		out = -out
	var top: Vector3 = at.origin - down * size.z * 0.5 + out * size.y * 0.5 - right * size.x * 0.5
	var rows: int = ceili(size.z / TILE.y)
	var rng: RandomNumberGenerator = tiles.rng
	for row: int in rows:
		var from: float = maxf(rng.randfn(0.1, 0.35), -0.1)
		var to: float = size.x - maxf(rng.randfn(0.1, 0.4), -0.1)
		var x: float = from
		while x < to:
			var gone: float = 0.07 + 0.1 * float(row) / rows
			if rng.randf() > gone:
				tiles.tint = Color(1.0, rng.randf_range(0.88, 1.0), rng.randf_range(0.85, 1.0)) * rng.randf_range(0.6, 1.0)
				tiles.ash = rng.randf_range(0.5, 0.95)
				tiles.burn = 0.7 if rng.randf() < 0.1 else 0.0
				var slip: Vector3 = down * maxf(rng.randfn(0.0, 0.035), 0.0) + right * rng.randfn(0.0, 0.012)
				var a: Vector3 = top + right * x + down * row * TILE.y + slip + out * 0.004
				var b: Vector3 = a + right * (TILE.x - 0.008) + down * rng.randfn(0.0, 0.012)
				var lift: Vector3 = out * (0.036 + absf(rng.randfn(0.0, 0.012)))
				var c: Vector3 = b + down * (TILE.y + 0.03) + lift
				var d: Vector3 = a + down * (TILE.y + 0.03) + lift
				var uv: Vector2 = Vector2(rng.randf(), rng.randf()) * 4.0
				tiles.quad(a, b, c, d, uv)
				tiles.quad(d, c, c - out * 0.02, d - out * 0.02, uv)
			x += TILE.x
	wood.ash = 0.4
	for row: int in rows + 1:
		wood.tint = FarmHouse.DARK * wood.rng.randf_range(0.7, 1.0)
		var foot: Vector3 = top + down * minf(row * TILE.y + 0.03, size.z) - out * 0.03
		var ends: Vector2 = Vector2(wood.rng.randf_range(0.0, 0.5), wood.rng.randf_range(0.0, 0.7))
		wood.board(foot + right * 0.6, foot - right * ends.x, 0.05, 0.03, down, Vector2(0.3, 1.0))
		wood.board(foot + right * (size.x - 0.6), foot + right * (size.x + ends.y), 0.05, 0.03, down, Vector2(0.3, 1.0))
		wood.board(foot + right * 0.6, foot + right * (size.x - 0.6), 0.05, 0.03, down, Vector2(0.3, 0.3))
	# The sheet of boards under them, so that no light comes through.
	wood.burn = 0.9
	wood.quad(
		top - out * 0.05, top + right * size.x - out * 0.05, top + right * size.x + down * size.z - out * 0.05,
		top + down * size.z - out * 0.05,
	)
	wood.burn = 0.0


## What is left of its rafters stands on the walls, burnt to points; the
## stalls' posts, and a manger along the north wall.
func _build_byre(wood: FarmMesh) -> void:
	var north: AABB = _plan.box("Byre/Walls/NorthHigh")
	var low: AABB = _plan.box("Byre/Walls/NorthLow")
	var rng: RandomNumberGenerator = wood.rng
	wood.ash = 0.6
	for index: int in 11:
		var x: float = -13.2 + index * 1.7 + rng.randf_range(-0.15, 0.15)
		var wall: AABB = north if x < north.end.x else low
		if rng.randf() < 0.25:
			continue
		var foot: Vector3 = Vector3(x, wall.end.y + 0.02, wall.get_center().z + 0.05)
		var reach: float = rng.randf_range(0.5, 1.9)
		wood.tint = FarmHouse.DARK
		wood.board(
			foot, foot + Vector3(rng.randf_range(-0.1, 0.1), reach * 0.62, reach * 0.8), 0.09, 0.14, Vector3.RIGHT, Vector2(0.35, 1.0)
		)
	# Low, all of it: nobody may get from there up onto the walls.
	var manger: AABB = _plan.box("Byre/Stalls/Manger")
	var brim: float = manger.end.y
	for path: String in _plan.names("Byre/Stalls"):
		if path.ends_with("Manger"):
			continue
		var post: AABB = _plan.box(path)
		var x: float = post.get_center().x
		var z: float = post.get_center().z
		wood.tint = FarmHouse.DARK * 1.1
		wood.board(Vector3(x, -0.1, z), Vector3(x + rng.randf_range(-0.02, 0.02), post.end.y, z), 0.13, 0.13, Vector3.RIGHT, Vector2(0.1, 0.95))
		wood.board(Vector3(x, brim - 0.05, -19.0), Vector3(x, brim - 0.03, z), 0.18, 0.035, Vector3.UP, Vector2(0.2, 0.55))
	wood.tint = FarmHouse.DARK * 1.2
	var from: Vector3 = Vector3(manger.position.x, brim - 0.02, manger.end.z - 0.15)
	var to: Vector3 = Vector3(manger.end.x, brim - 0.04, from.z)
	wood.board(from, to, 0.3, 0.04, Vector3.UP, Vector2(0.15, 0.6))
	var foot: Vector3 = Vector3(0.0, -0.17, -0.16)
	wood.board(from + foot, to + foot, 0.34, 0.04, Vector3.BACK, Vector2(0.15, 0.6))
