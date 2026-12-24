class_name FarmThings
extends Node3D
## What lies about at Cold Acre: ash the wind has banked against its walls,
## the marks of somebody dragged from the coat to the gate and out, the prints
## of what walked on either side, the ruts of a cart, and the gate itself,
## off its post.

## Prints: how long a stride is, how far to either side of the middle the
## feet go, and how far each animal went beside the drag marks, m.
const STRIDE: float = 0.92
const GAIT: float = 0.16
const BESIDE: float = 0.82
const PRINT: float = 0.17
## The cart went in at the gate toward the byre, m between its wheels.
const TRACK: Array[Vector2] = [
	Vector2(38.0, 6.6), Vector2(34.0, 8.6), Vector2(27.0, 10.2), Vector2(19.0, 8.0), Vector2(12.0, 1.0), Vector2(7.6, -3.2),
]
const AXLE: float = 1.36
## The ruts and the gate are drawn no further than this, m, and the prints no
## further than this from the middle of the marks they go beside.
const SEEN_TO: float = 86.0
const PRINTS_SEEN_TO: float = 41.0
## Banks of ash: foot of the wall from, to (x and z), how high and how far
## out, m; it lies to the left of the way from one to the other.
const BANKS: Array[Array] = [
	[Vector2(20.0, -11.6), Vector2(20.0, -4.4), 0.34, 1.2], [Vector2(20.1, -4.5), Vector2(13.0, -4.5), 0.26, 0.9],
	[Vector2(7.98, -11.5), Vector2(10.6, -11.5), 0.2, 0.7], [Vector2(12.0, -11.5), Vector2(20.1, -11.5), 0.3, 1.0],
	[Vector2(8.0, -7.4), Vector2(8.0, -11.6), 0.22, 0.8], [Vector2(-9.0, 23.48), Vector2(-4.4, 23.48), 0.32, 0.9],
	[Vector2(0.6, 23.48), Vector2(5.1, 23.48), 0.36, 1.0], [Vector2(5.0, 23.4), Vector2(5.0, 32.6), 0.42, 1.4],
	[Vector2(-9.0, 32.6), Vector2(-9.0, 23.4), 0.3, 1.1], [Vector2(-30.48, -15.5), Vector2(-30.48, -12.5), 0.16, 0.6],
	[Vector2(-35.5, -15.52), Vector2(-30.5, -15.52), 0.34, 1.0], [Vector2(-18.22, 2.2), Vector2(-18.22, -10.8), 0.36, 1.3],
	[Vector2(-5.2, 2.22), Vector2(-18.2, 2.22), 0.24, 0.9], [Vector2(6.0, -14.6), Vector2(6.0, -19.5), 0.3, 1.1],
	[Vector2(-14.0, -19.52), Vector2(6.0, -19.52), 0.4, 1.4], [Vector2(5.5, -19.02), Vector2(-13.4, -19.02), 0.3, 0.7],
	[Vector2(19.54, -4.96), Vector2(19.54, -11.0), 0.2, 0.6], [Vector2(-13.52, -15.0), Vector2(-13.52, -19.0), 0.28, 0.8],
]

## Height over the ground at which nothing drifted lies on a bank any more,
## and from which it is all drift, m: at its rim it is as coarse as the ground.
const RIM_BARE: float = -0.03
const RIM_COVERED: float = 0.07

@export var ash: Material
@export var timber: Material

var _soft: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	_soft.vertex_color_use_as_albedo = true
	# Otherwise one renderer reads the tones as linear and the other as sRGB.
	_soft.vertex_color_is_srgb = true
	_soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_soft.roughness = 1.0
	_soft.metallic_specular = 0.1
	_bank_ash()
	_lay_drag()
	_press_prints()
	_draw_ruts()
	_drop_gate()


func _bank_ash() -> void:
	var heap: FarmMesh = FarmMesh.new(61)
	var lying: PackedFloat32Array = PackedFloat32Array()
	for bank: Array in BANKS:
		var from: Vector2 = bank[0]
		var to: Vector2 = bank[1]
		var way: Vector2 = (to - from).normalized()
		var out: Vector2 = Vector2(way.y, -way.x)
		var steps: int = maxi(ceili(from.distance_to(to) / 0.9), 3)
		# The rooms of the house and the byre have a floor of their own.
		var floor_y: float = 0.12 if from.x == 19.54 else 0.0
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
		for step: int in steps + 1:
			var along: float = float(step) / steps
			var foot: Vector2 = from.lerp(to, along)
			var full: float = 0.5 + 0.5 * sin(PI * clampf(along, 0.0, 1.0)) * (0.7 + 0.3 * sin(foot.x * 1.3 + foot.y * 1.7))
			if step == 0 or step == steps:
				full = 0.12
			var high: float = bank[2] * full
			var far: float = bank[3] * (0.75 + 0.4 * full)
			# Its rim runs out unevenly, under the ground.
			far *= 1.0 + 0.16 * sin(foot.x * 2.9 + foot.y * 3.7) + 0.09 * sin(foot.x * 7.3 - foot.y * 6.1)
			var shape: Array[Vector2] = [Vector2(-0.05, high), Vector2(0.24, high * 0.72), Vector2(0.62, high * 0.2), Vector2(1.0, -0.03)]
			for row: int in 4:
				var at: Vector2 = foot + out * far * shape[row].x
				rows[row].append(Vector3(at.x, floor_y + shape[row].y, at.y))
		for row: PackedVector3Array in rows:
			row.reverse()
		heap.skin(rows)
		for row: PackedVector3Array in rows:
			for point: Vector3 in row:
				lying.append(smoothstep(RIM_BARE, RIM_COVERED, point.y - floor_y))
	heap.set_ash(lying)
	heap.place(self, "Banks", ash)


## Laid before anybody comes: the crew finds it.
func _lay_drag() -> void:
	var groove: DragGroove = DragGroove.new()
	add_child(groove)
	var from: Vector2 = FarmYard.DRAG_FROM.lerp(FarmYard.DRAG_TO, 0.02)
	var to: Vector2 = FarmYard.DRAG_FROM.lerp(FarmYard.DRAG_TO, 0.985)
	var side: Vector2 = (to - from).normalized().orthogonal()
	var points: PackedVector3Array = PackedVector3Array()
	var steps: int = ceili(from.distance_to(to) / 0.62)
	for step: int in steps + 1:
		var along: float = float(step) / steps
		# Not a ruler's line: whoever pulled had to change their grip.
		var wander: float = 0.16 * sin(along * 21.0) + 0.07 * sin(along * 57.0)
		var at: Vector2 = from.lerp(to, along) + side * wander * smoothstep(0.0, 0.05, along) * smoothstep(1.0, 0.95, along)
		points.append(Vector3(at.x, height_at(at), at.y))
	groove.lay(points)


## The ground here, m: the yard's tiles lie on it.
static func height_at(at: Vector2) -> float:
	var in_yard: float = minf(minf(at.x + 18.0, 7.0 - at.x), minf(at.y + 14.0, 2.0 - at.y))
	return 0.036 * smoothstep(-0.1, 0.25, in_yard)


## Two of them, one to either side, walking.
func _press_prints() -> void:
	var paw: SurfaceTool = SurfaceTool.new()
	paw.begin(Mesh.PRIMITIVE_TRIANGLES)
	paw.set_normal(Vector3.UP)
	paw.set_color(Color(0.13, 0.124, 0.118, 0.78))
	_pad(paw, Vector2(0.0, 0.16), Vector2(0.34, 0.27), 6)
	for toe: Vector3 in [Vector3(-0.36, -0.2, 0.13), Vector3(-0.14, -0.42, 0.14), Vector3(0.14, -0.42, 0.14), Vector3(0.36, -0.2, 0.13)]:
		_pad(paw, Vector2(toe.x, toe.y), Vector2(toe.z * 0.8, toe.z * 1.35), 5)
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = paw.commit()
	many.mesh.surface_set_material(0, _soft)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 62
	var from: Vector2 = FarmYard.DRAG_FROM
	var to: Vector2 = FarmYard.DRAG_TO
	var way: Vector2 = (to - from).normalized()
	var places: Array[Transform3D] = []
	for animal: float in [-1.0, 1.0]:
		var along: float = 1.0
		while along < from.distance_to(to) - 1.5:
			for foot: float in [-1.0, 1.0]:
				# Fore and hind of a side fall almost together.
				for pair: float in [0.0, 0.21]:
					var gone: float = along + pair + (STRIDE * 0.5 if foot > 0.0 else 0.0) + rng.randf_range(-0.04, 0.04)
					var out: float = animal * (BESIDE + 0.12 * sin(gone * 0.8 + animal)) + foot * GAIT * 0.6 + rng.randf_range(-0.02, 0.02)
					var at: Vector2 = from + way * gone + way.orthogonal() * out
					# None is pressed into the wall they went round.
					if absf(at.y - 2.0) < 0.35 and (at.x < -5.2 or at.x > -2.8):
						continue
					var turn: Basis = Basis(Vector3.UP, atan2(-way.x, -way.y) + rng.randf_range(-0.16, 0.16))
					places.append(Transform3D(turn * Basis.from_scale(Vector3.ONE * PRINT * rng.randf_range(0.9, 1.08)), Vector3(at.x, height_at(at) + 0.014, at.y)))
			along += STRIDE * rng.randf_range(0.94, 1.06)
	many.instance_count = places.size()
	for index: int in places.size():
		many.set_instance_transform(index, places[index])
	var prints: MultiMeshInstance3D = MultiMeshInstance3D.new()
	prints.name = "Prints"
	prints.multimesh = many
	_lie(prints, PRINTS_SEEN_TO)


func _pad(tool: SurfaceTool, middle: Vector2, size: Vector2, sides: int) -> void:
	for side: int in sides - 2:
		for corner: int in [0, side + 1, side + 2]:
			var angle: float = TAU * corner / sides
			tool.add_vertex(Vector3(middle.x + sin(angle) * size.x, 0.0, middle.y - cos(angle) * size.y))


func _draw_ruts() -> void:
	var curve: Curve2D = Curve2D.new()
	for index: int in TRACK.size():
		var lean: Vector2 = (TRACK[mini(index + 1, TRACK.size() - 1)] - TRACK[maxi(index - 1, 0)]) * 0.17
		curve.add_point(TRACK[index], -lean, lean)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 0
	var length: float = curve.get_baked_length()
	var steps: int = 44
	for wheel: float in [-0.5, 0.5]:
		for step: int in steps + 1:
			var along: float = float(step) / steps
			var at: Transform2D = curve.sample_baked_with_rotation(along * length)
			var side: Vector2 = at.x.orthogonal()
			var clear: float = smoothstep(0.0, 0.12, along) * smoothstep(1.0, 0.9, along) * (0.6 + 0.4 * sin(along * 34.0 + wheel * 3.0))
			for part: Vector3 in [Vector3(-0.13, 0.28, 0.0), Vector3(-0.05, 0.19, 0.6), Vector3(0.05, 0.19, 0.6), Vector3(0.13, 0.28, 0.0)]:
				var place: Vector2 = at.origin + side * (wheel * AXLE + part.x)
				tool.set_color(Color(part.y, part.y * 0.96, part.y * 0.92, part.z * clear))
				tool.set_normal(Vector3(side.x * -part.x, 1.0, side.y * -part.x).normalized())
				tool.add_vertex(Vector3(place.x, 0.012, place.y))
			if step < steps:
				for part: int in 3:
					var here: int = count + step * 4 + part
					for corner: int in [here, here + 4, here + 1, here + 1, here + 4, here + 5]:
						tool.add_index(corner)
		count += (steps + 1) * 4
	var ruts: MeshInstance3D = MeshInstance3D.new()
	ruts.name = "Ruts"
	ruts.mesh = tool.commit()
	_soft.cull_mode = BaseMaterial3D.CULL_DISABLED
	ruts.mesh.surface_set_material(0, _soft)
	_lie(ruts, SEEN_TO)


func _lie(figure: GeometryInstance3D, seen_to: float) -> void:
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	FarmMesh.end_at(figure, seen_to)
	add_child(figure)


## A five-barred gate, flat in the ash where it fell inward.
func _drop_gate() -> void:
	var wood: FarmMesh = FarmMesh.new(63)
	wood.frame = Transform3D(Basis(Vector3.UP, 0.62) * Basis(Vector3.RIGHT, -1.53), Vector3(31.3, 0.07, 9.4))
	wood.ash = 0.55
	var grey: Color = Color(0.72, 0.65, 0.57)
	for x: float in [-1.2, 1.2]:
		wood.tint = grey * 0.85
		wood.board(Vector3(x, -0.05, 0.0), Vector3(x, 1.24, 0.0), 0.1, 0.07, Vector3.RIGHT)
	for y: float in [0.1, 0.36, 0.62, 0.88, 1.14]:
		wood.tint = grey * wood.rng.randf_range(0.8, 1.05)
		# One bar broke when it came down.
		var to: float = 1.22 if y != 0.62 else 0.35
		wood.board(Vector3(-1.22, y, 0.012), Vector3(to, y, 0.012), 0.09, 0.025, Vector3.UP)
	wood.tint = grey * 0.9
	wood.board(Vector3(-1.15, 0.12, -0.03), Vector3(1.12, 1.1, -0.03), 0.09, 0.025, Vector3.UP)
	# Its strap hinges.
	wood.ash = 0.2
	wood.tint = Color(0.2, 0.11, 0.07)
	for y: float in [0.1, 1.14]:
		wood.board(Vector3(-1.32, y, 0.034), Vector3(-0.8, y, 0.034), 0.05, 0.008, Vector3.UP)
	FarmMesh.end_at(wood.place(self, "Gate", timber), SEEN_TO)
