class_name KitRelics
extends RefCounted
## What the land and the last weeks left: bedrock and fallen rock, a box that
## came down under a canopy and was torn open.

const MODULES: Dictionary[StringName, Vector3] = {
	&"rock": Vector3(2.4, 1.6, 2.0), &"canopy": Vector3(3.6, 3.2, 1.6),
	&"canopy_down": Vector3(2.8, 0.22, 2.0), &"torn_box": Vector3(2.0, 0.9, 1.2),
	&"box_lid": Vector3(1.9, 0.18, 1.0),
}
## Hung in a tree, and too thin to stop anything.
const RAISED: Array[StringName] = [&"canopy"]
const NOT_SOLID: Array[StringName] = [&"canopy"]
## What is solid of a rock keeps within its round corners.
const SOFT: Array[StringName] = [&"rock"]
## How much narrower the top of a rock is, from far off.
const NARROWS: float = 0.32
## Its six sides are a little further out than its size, or it would look
## slighter than the full one.
const FAR_SIZE: float = 1.08
const ORANGE: Color = Color(1.0, 0.33, 0.06)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"rock": _rock(work)
		&"canopy": _canopy(work)
		&"canopy_down": _canopy_down(work)
		&"torn_box": _box(work)
		&"box_lid": _lid(work)


## A block of bedrock (KitRock).
static func _rock(work: KitWork) -> void:
	var measure: Vector3 = work.size + Vector3(0.0, 0.35, 0.0)
	var middle: Vector3 = Vector3(0.0, work.size.y * 0.5 - 0.17, 0.0)
	KitRock.build(work)
	work.reach(middle, measure * 1.12)
	var plain: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis.IDENTITY, middle), measure * FAR_SIZE * 0.5, KitWork.STONE
	)
	plain.narrows = NARROWS
	work.plains.append(plain)


## Orange cloth caught by its top edge between two limbs: it hangs in folds,
## torn into strips below. The one strong colour out here.
static func _canopy(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size * Vector3(1.1, 1.15, 1.4))
	# As deep as its folds, and as far as it drifts.
	var plain: Vector3 = Vector3(work.size.x * 0.42, work.size.y * 0.38, 0.2)
	work.plains.append(
		ScenerySolid.make(
			Transform3D(Basis.IDENTITY, Vector3(0.15, work.size.y * 0.6, 0.15)), plain, KitWork.WOOD
		)
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	by.ash = work.ash * 0.5
	var strips: int = 5
	for strip: int in strips:
		by.tint = ORANGE * by.rng.randf_range(0.72, 0.95) if strip != 3 else Color(0.62, 0.58, 0.52)
		var from: float = float(strip) / strips
		var to: float = float(strip + 1) / strips
		var long: float = work.size.y * by.rng.randf_range(0.45, 1.0)
		var drift: float = by.rng.randf_range(0.1, 0.5)
		var rows: Array[PackedVector3Array] = []
		for row: int in 7:
			var down: float = row / 6.0
			var points: PackedVector3Array = PackedVector3Array()
			for column: int in 5:
				var across: float = lerpf(from, to, column / 4.0)
				var narrow: float = lerpf(1.0, 0.55, down * down)
				var x: float = (lerpf((from + to) * 0.5, across, narrow) - 0.5) * work.size.x
				var hung: float = work.size.y - sin(across * PI) * 0.5 - down * long
				points.append(
					Vector3(
						x + drift * down * down * 0.8, hung,
						sin(across * 17.0 + down * 1.5) * 0.17 * (0.4 + down) + drift * down
					)
				)
			rows.append(points)
		by.skin(rows, true, [0.1, 0.05, 0.0, 0.1, 0.25, 0.5, 0.9])
	for line: int in 4:
		var x: float = (line / 3.0 - 0.5) * work.size.x * 0.9
		work.pole(
			Vector3(x, work.size.y * 0.7, 0.1), Vector3(x * 0.4 + 0.5, 0.0, 0.5), 0.009, 0.007,
			Vector2(0.2, 0.2), false, SceneryMaterials.CLOTH, 3
		)


## A piece of it that came down and has been blown flat.
static func _canopy_down(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	by.tint = ORANGE * 0.8
	by.ash = work.ash * 0.45
	var rows: Array[PackedVector3Array] = []
	for row: int in 8:
		var z: float = row / 7.0 * 2.0 - 1.0
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in 11:
			var x: float = column / 10.0 * 2.0 - 1.0
			var edge: float = maxf(absf(x), absf(z))
			var fold: float = absf(sin(x * 5.0 + z * 2.0 + work.shape)) * absf(cos(z * 4.0 - x))
			points.append(
				Vector3(
					x * work.size.x * 0.5 * (1.0 - 0.14 * absf(sin(z * 7.0))),
					-0.03 if edge > 0.99 else 0.02 + fold * (work.size.y - 0.03),
					z * work.size.z * 0.5 * (1.0 - 0.2 * absf(sin(x * 6.0)))
				)
			)
		rows.append(points)
	by.skin(rows, true)


## Boards in an iron frame, stove in and empty; claws have been along it.
static func _box(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var tilt: Basis = Basis.from_euler(Vector3(0.1, 0.0, -0.07))
	var frame: Transform3D = Transform3D(tilt, Vector3(0.0, 0.02, 0.0))
	work.solid(frame * Vector3(0.0, half.y, 0.0), work.size, KitWork.WOOD, tilt)
	for side: float in [-1.0, 1.0]:
		for board: int in 4:
			var y: float = (board + 0.5) / 4.0 * work.size.y
			var is_out: bool = side > 0.0 and (board == 2 or board == 1)
			var left: float = -half.x * 0.3 if is_out else half.x
			work.beam(
				frame * Vector3(-half.x, y, side * half.z),
				frame * Vector3(left, y + (0.05 if is_out else 0.0), side * half.z),
				work.size.y / 4.0 - 0.012, 0.03, tilt.y, Vector2(0.1, 0.9 if is_out else 0.15),
				false
			)
			work.beam(
				frame * Vector3(side * half.x, y, -half.z),
				frame * Vector3(side * half.x, y, half.z), work.size.y / 4.0 - 0.012, 0.03, tilt.y,
				Vector2(0.1, 0.2), false
			)
		for x: float in [-1.0, 1.0]:
			work.iron(
				frame * Vector3(x * half.x, 0.0, side * half.z),
				frame * Vector3(x * half.x, work.size.y + 0.02, side * half.z), 0.07, 0.07, tilt.x,
				false
			)
		work.iron(
			frame * Vector3(-half.x, work.size.y, side * half.z),
			frame * Vector3(half.x, work.size.y, side * half.z), 0.06, 0.05, tilt.y, false
		)
	work.beam(
		frame * Vector3(-half.x, 0.06, 0.0), frame * Vector3(half.x, 0.06, 0.0), work.size.z - 0.04,
		0.04, tilt.z, Vector2(0.2, 0.2), false
	)
	for claw: int in 4:
		var x: float = half.x * 0.35 + claw * 0.09
		work.beam(
			frame * Vector3(x, work.size.y * 0.95, -half.z - 0.018),
			frame * Vector3(x - 0.25, work.size.y * 0.2, -half.z - 0.018), 0.022, 0.012, tilt.x,
			Vector2(1.0, 1.0), false
		)
	KitGround.bank(
		work, Vector3(0.0, 0.08, 0.0), Vector3(work.size.x * 0.9, 0.22, work.size.z * 0.8)
	)


static func _lid(work: KitWork) -> void:
	var tilt: Basis = Basis(Vector3.BACK, 0.05)
	for board: int in 4:
		var z: float = ((board + 0.5) / 4.0 - 0.5) * work.size.z
		var short: float = 0.0 if board != 1 else 0.7
		work.beam(
			tilt * Vector3(-work.size.x * 0.5, 0.08, z),
			tilt * Vector3(work.size.x * 0.5 - short, 0.08, z), work.size.z / 4.0 - 0.012, 0.028,
			Vector3.BACK, Vector2(0.1, 0.9 if short > 0.0 else 0.2), false
		)
	for x: float in [-0.4, 0.4]:
		work.iron(
			tilt * Vector3(x * work.size.x, 0.1, -work.size.z * 0.5),
			tilt * Vector3(x * work.size.x, 0.1, work.size.z * 0.5), 0.05, 0.014, Vector3.RIGHT,
			false
		)
