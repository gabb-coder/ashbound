class_name KitFarm
extends RefCounted
## What a farm worked with, left out where the last day ended: plough,
## harrow, roller, hen house.

const MODULES: Dictionary[StringName, Vector3] = {
	&"plough": Vector3(2.7, 0.95, 0.7), &"harrow": Vector3(1.5, 0.22, 1.4),
	&"roller": Vector3(2.4, 0.75, 1.7), &"hen_box": Vector3(2.0, 1.9, 1.5),
}
const RAISED: Array[StringName] = []


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"plough": _plough(work)
		&"harrow": _harrow(work)
		&"roller": _roller(work)
		&"hen_box": _hen_house(work)


## A beam, two stilts to hold it by, share, mouldboard and a small wheel.
static func _plough(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	work.beam(Vector3(-0.35, 0.42, 0.0), Vector3(half, 0.5, 0.0), 0.09, 0.11, Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-0.1, 0.22, side * 0.06), Vector3(-half, work.size.y, side * 0.3), 0.055, 0.07,
			Vector3.BACK, Vector2(work.burn * 0.4, work.burn)
		)
	work.beam(
		Vector3(-half * 0.68, 0.68, -0.22), Vector3(-half * 0.68, 0.68, 0.22), 0.045, 0.045,
		Vector3.UP
	)
	work.iron(Vector3(-0.42, 0.04, 0.0), Vector3(0.42, 0.04, 0.0), 0.09, 0.07, Vector3.BACK, false)
	work.iron(Vector3(0.05, 0.04, 0.0), Vector3(0.0, 0.46, 0.0), 0.06, 0.12, Vector3.BACK, false)
	work.iron(Vector3(0.62, 0.52, 0.0), Vector3(0.5, 0.05, 0.0), 0.02, 0.09, Vector3.BACK, false)
	work.iron(
		Vector3(half - 0.05, 0.42, 0.0), Vector3(half + 0.12, 0.56, 0.0), 0.05, 0.05, Vector3.BACK,
		false
	)
	KitCarts.wheel(work, Transform3D(Basis.IDENTITY, Vector3(half - 0.42, 0.17, 0.09)), 0.18)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = Color(0.7, 0.62, 0.56)
	by.gloss = 0.3
	var rows: Array[PackedVector3Array] = []
	for row: int in 4:
		var up: float = 1.0 - row / 3.0
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in 6:
			var along: float = column / 5.0
			points.append(
				Vector3(
					lerpf(-0.55, 0.45, along), 0.04 + up * 0.34 * (1.0 - along * 0.55),
					0.05 + (1.0 - along) * (0.1 + up * up * 0.26)
				)
			)
		rows.append(points)
	by.skin(rows, true)


## Iron tines in a frame of bars, its chain still laid out before it.
static func _harrow(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for bar: int in 5:
		var z: float = (bar / 4.0 - 0.5) * work.size.z * 0.94
		work.iron(
			Vector3(-half.x, 0.12, z - 0.12), Vector3(half.x, 0.12, z + 0.12), 0.05, 0.04,
			Vector3.BACK, false
		)
		for tine: int in 5:
			var x: float = (tine / 4.0 - 0.5) * work.size.x * 0.92
			var at: Vector3 = Vector3(x, 0.0, z + x / work.size.x * 0.24)
			work.iron(
				at - Vector3.UP * 0.04, at + Vector3.UP * 0.19, 0.022, 0.022, Vector3.RIGHT, false
			)
	for side: float in [-0.7, 0.0, 0.7]:
		work.iron(
			Vector3(side * half.x, 0.14, -half.z), Vector3(side * half.x, 0.14, half.z), 0.045,
			0.03, Vector3.RIGHT, false
		)
	for link: int in 9:
		var at: Vector3 = Vector3(half.x + 0.04 + link * 0.075, 0.03, 0.1 * sin(link * 0.7))
		work.iron(
			at, at + Vector3(0.085, 0.0, 0.02), 0.035 if link % 2 == 0 else 0.012,
			0.012 if link % 2 == 0 else 0.035, Vector3.BACK, false
		)


## A stone roller in a timber frame, the pole it was drawn by on the ground.
static func _roller(work: KitWork) -> void:
	var out: float = 0.33
	var half: float = work.size.z * 0.5
	var x: float = -work.size.x * 0.5 + out + 0.08
	for turn: float in [0.0, PI * 0.25]:
		work.solid(
			Vector3(x, out - 0.03, 0.0), Vector3(out * 1.62, out * 1.62, work.size.z * 0.78),
			KitWork.STONE, Basis(Vector3.BACK, turn)
		)
	if work.is_drawn:
		var by: KitMesh = work.mesh(KitWork.DRESSED)
		by.tint = work.stone_tint * 0.44
		by.burn = work.burn * 0.2
		var rows: Array[PackedVector3Array] = []
		for ring: Vector2 in [
			Vector2(0.02, -0.39), Vector2(0.96, -0.39), Vector2(1.0, -0.37), Vector2(1.0, 0.37),
			Vector2(0.96, 0.39), Vector2(0.02, 0.39)
		]:
			var row: PackedVector3Array = PackedVector3Array()
			for corner: int in 15:
				var angle: float = TAU * corner / 14.0
				row.append(
					Vector3(
						x + sin(angle) * ring.x * out, out - 0.03 + cos(angle) * ring.x * out,
						ring.y * work.size.z
					)
				)
			rows.append(row)
		by.skin(rows)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(x - 0.36, 0.44, side * half * 0.86), Vector3(x + 0.7, 0.4, side * half * 0.86),
			0.09, 0.1, Vector3.BACK
		)
		work.iron(
			Vector3(x, 0.3, side * half * 0.76), Vector3(x, 0.3, side * half * 0.94), 0.06, 0.06,
			Vector3.RIGHT, false
		)
	for at: float in [-0.34, 0.66]:
		work.beam(
			Vector3(x + at, 0.45 if at < 0.0 else 0.41, -half * 0.98),
			Vector3(x + at, 0.45 if at < 0.0 else 0.41, half * 0.98), 0.1, 0.09, Vector3.RIGHT
		)
	work.beam(
		Vector3(x + 0.66, 0.4, 0.0), Vector3(work.size.x * 0.5, 0.06, 0.12), 0.08, 0.08,
		Vector3.BACK, Vector2(work.burn * 0.4, work.burn)
	)


## A boarded box on four stones, a pitched lid of boards, a pop hole with its
## ramp down.
static func _hen_house(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var foot: float = 0.35
	var eaves: float = work.size.y - 0.45
	work.solid(
		Vector3(0.0, (foot + eaves) * 0.5, 0.0), Vector3(work.size.x, eaves - foot, work.size.z),
		KitWork.WOOD
	)
	for x: float in [-0.84, 0.84]:
		for z: float in [-0.8, 0.8]:
			work.dressed(
				Vector3(x * half.x, foot * 0.5 - 0.08, z * half.z),
				Vector3(0.32, foot + 0.14, 0.32), Basis(Vector3.UP, x * z), false
			)
	var boards: int = 5
	for board: int in boards:
		var y: float = foot + (board + 0.5) / boards * (eaves - foot)
		var wide: float = (eaves - foot) / boards + 0.02
		var lap: Basis = Basis(Vector3.RIGHT, 0.07)
		var singe: Vector2 = Vector2(work.burn * 0.4, work.burn)
		for side: float in [-1.0, 1.0]:
			work.beam(
				Vector3(side * half.x, y, -half.z), Vector3(side * half.x, y, half.z), wide, 0.022,
				Vector3(side * lap.y.z, lap.y.y, 0.0), singe, false
			)
			if side > 0.0 and board > 0 and board < 3:
				# The pop hole is cut out of the front.
				work.beam(
					Vector3(-half.x, y, half.z), Vector3(-0.45, y, half.z), wide, 0.022, lap.y,
					singe, false
				)
				work.beam(
					Vector3(0.0, y, half.z), Vector3(half.x, y, half.z), wide, 0.022, lap.y, singe,
					false
				)
				continue
			work.beam(
				Vector3(-half.x, y, side * half.z), Vector3(half.x, y, side * half.z), wide, 0.022,
				Vector3(0.0, lap.y.y, side * lap.y.z), singe, false
			)
	work.beam(
		Vector3(-half.x, foot + 0.03, 0.0), Vector3(half.x, foot + 0.03, 0.0), work.size.z, 0.05,
		Vector3.BACK, Vector2(-1.0, -1.0), false
	)
	_lid(work, half, eaves)
	var ramp: Vector3 = Vector3(-0.22, foot + 0.02, half.z)
	work.beam(
		ramp, Vector3(-0.22, 0.0, half.z + 0.85), 0.3, 0.03, Vector3.RIGHT, Vector2(-1.0, -1.0),
		false
	)
	for step: int in 4:
		var at: Vector3 = ramp.lerp(
			Vector3(-0.22, 0.0, half.z + 0.85), (step + 1) / 5.0
		) + Vector3.UP * 0.025
		work.beam(
			at - Vector3.RIGHT * 0.14, at + Vector3.RIGHT * 0.14, 0.03, 0.02, Vector3.BACK,
			Vector2(-1.0, -1.0), false
		)


static func _lid(work: KitWork, half: Vector3, eaves: float) -> void:
	var ridge: Vector3 = Vector3(0.0, eaves + 0.45, 0.0)
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = Vector3(0.0, eaves - 0.05, side * (half.z + 0.14))
		var way: Vector3 = edge - ridge
		var out: Basis = Basis(Vector3.RIGHT, atan2(-way.y, side * way.z) * side)
		work.solid(
			(ridge + edge) * 0.5, Vector3(half.x * 2.0 + 0.24, 0.05, way.length()), KitWork.WOOD,
			out
		)
		for board: int in 5:
			if side > 0.0 and board == 3 and work.shape % 2 == 0:
				continue
			var at: Vector3 = ridge + way * (board + 0.5) / 5.0 + Vector3.UP * (0.01 * (4 - board))
			work.beam(
				at - Vector3.RIGHT * (half.x + 0.12), at + Vector3.RIGHT * (half.x + 0.12),
				way.length() / 5.0 + 0.02, 0.022, way, Vector2(work.burn * 0.5, work.burn), false
			)
	# The gable ends under it.
	for x: float in [-1.0, 1.0]:
		for board: int in 2:
			var y: float = eaves + 0.1 + board * 0.18
			var wide: float = half.z * (1.0 - (y - eaves) / 0.47)
			work.beam(
				Vector3(x * half.x, y, -wide), Vector3(x * half.x, y, wide), 0.2, 0.022, Vector3.UP,
				Vector2(-1.0, -1.0), false
			)
