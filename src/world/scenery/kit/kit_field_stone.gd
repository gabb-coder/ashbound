class_name KitFieldStone
extends RefCounted
## Stone laid without mortar: field walls, a stile, gate stones.

const MODULES: Dictionary[StringName, Vector3] = {
	&"field_wall": Vector3(4.0, 1.25, 0.5), &"field_wall_low": Vector3(4.0, 0.8, 0.5),
	&"field_wall_end": Vector3(3.0, 1.25, 0.5), &"stile": Vector3(1.6, 1.25, 0.5),
	&"gate_stone": Vector3(0.6, 1.6, 0.6),
}
const RAISED: Array[StringName] = []
## How much thinner such a wall is under its cope than at its foot.
const BATTER: float = 0.72
const COPE: float = 0.2


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"field_wall": _wall(work, 0.0)
		&"field_wall_low": _wall(work, 0.3)
		&"field_wall_end": _wall(work, 0.0, true)
		&"stile": _stile(work)
		&"gate_stone": _gate_stone(work)


## A dry wall, leaning in from its foot, stones on edge along its top; of a
## `ruin` the cope is mostly gone. `is_end`: it stops at +x.
static func _wall(work: KitWork, ruin: float, is_end: bool = false) -> void:
	var long: float = work.size.x
	var body: float = work.size.y - (COPE if ruin <= 0.0 else 0.05)
	var mean: float = work.size.z * (1.0 + BATTER) * 0.5
	work.solid(
		Vector3(0.0, (work.size.y - 0.04 - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(long, work.size.y - 0.04 + KitWork.FOUNDATION, mean), KitWork.STONE
	)
	work.reach(
		Vector3(0.0, work.size.y * 0.5, 0.0),
		Vector3(long + 0.16, work.size.y + 0.2, work.size.z + 0.16)
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.86
	by.burn = work.soot(0.35)
	by.ash = 0.0
	var foot: float = work.size.z * 0.5
	var top: float = foot * BATTER
	var out: float = foot * (1.0 + (1.0 - BATTER) * KitWork.FOUNDATION / body)
	var columns: int = maxi(roundi(long / 1.0), 1)
	var bulge: PackedFloat32Array = PackedFloat32Array()
	for column: int in columns + 1:
		bulge.append(0.0 if column == 0 or column == columns else by.rng.randf_range(-0.03, 0.04))
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = [
			PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()
		]
		for column: int in columns + 1:
			var x: float = (float(column) / columns - 0.5) * long * side
			var swell: float = bulge[column if side > 0.0 else columns - column]
			rows[0].append(Vector3(x, body, side * top))
			rows[1].append(Vector3(x, body * 0.5, side * ((foot + top) * 0.5 + swell)))
			rows[2].append(Vector3(x, 0.0, side * foot))
			rows[3].append(Vector3(x, -KitWork.FOUNDATION, side * out))
		by.skin(rows, false, [], Vector2(by.rng.randf(), by.rng.randf()) * 3.0)
	for side: float in [1.0, -1.0]:
		var x: float = side * long * 0.5
		by.quad(
			Vector3(x, body, side * top), Vector3(x, body, -side * top),
			Vector3(x, -KitWork.FOUNDATION, -side * out),
			Vector3(x, -KitWork.FOUNDATION, side * out), Vector2(by.rng.randf(), by.rng.randf())
		)
	_through_stones(work, body, foot, top)
	_cope(work, body, ruin)
	if is_end:
		_end_stones(work, body)


## Long stones right through the wall, their ends proud of both faces.
static func _through_stones(work: KitWork, body: float, foot: float, top: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var x: float = -work.size.x * 0.5 + by.rng.randf_range(0.4, 0.9)
	while x < work.size.x * 0.5 - 0.3:
		var y: float = body * by.rng.randf_range(0.48, 0.62)
		var deep: float = lerpf(foot, top, y / body) * 2.0 + by.rng.randf_range(0.08, 0.16)
		work.stone(
			Vector3(x, y, 0.0), Vector3(by.rng.randf_range(0.26, 0.4), 0.13, deep), Basis.IDENTITY,
			false, true
		)
		x += by.rng.randf_range(1.0, 1.7)


static func _cope(work: KitWork, body: float, ruin: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var x: float = -work.size.x * 0.5
	var last: float = work.size.x * 0.5
	var wide: float = work.size.z * BATTER
	while x < last - 0.04:
		var thick: float = by.rng.randf_range(0.14, 0.26)
		if ruin > 0.0:
			thick = by.rng.randf_range(0.24, 0.46)
		thick = minf(thick, last - x)
		var tall: float = COPE * by.rng.randf_range(0.85, 1.2)
		var middle: float = x + thick * 0.5
		x += thick
		if ruin > 0.0:
			# Its cope has gone: the last course lies open.
			tall = by.rng.randf_range(0.12, 0.2)
			work.stone(
				Vector3(
					middle, body + by.rng.randf_range(-0.08, 0.04), by.rng.randf_range(-0.04, 0.04)
				),
				Vector3(thick, tall, wide * by.rng.randf_range(0.8, 1.1)),
				Basis(Vector3.UP, by.rng.randf_range(-0.15, 0.15))
			)
			continue
		# Set on edge, each leaning on the one before it.
		work.stone(
			Vector3(middle, body + tall * 0.42, 0.0),
			Vector3(thick * 0.92, tall, wide * by.rng.randf_range(0.92, 1.15)),
			Basis(Vector3.BACK, by.rng.randf_range(0.05, 0.28))
		)


static func _end_stones(work: KitWork, body: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var y: float = 0.0
	while y < body - 0.05:
		var tall: float = minf(by.rng.randf_range(0.2, 0.3), body - y)
		var deep: float = work.size.z * lerpf(1.0, BATTER, y / body) + 0.05
		work.stone(
			Vector3(work.size.x * 0.5 - 0.16 + by.rng.randf_range(0.0, 0.05), y + tall * 0.5, 0.0),
			Vector3(0.42, tall * 0.98, deep)
		)
		y += tall


## A way over a field wall: long stones through it for steps, and a slot in
## its top.
static func _stile(work: KitWork) -> void:
	var high: float = work.size.y
	work.solid(
		Vector3(0.0, (high - 0.3 - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(work.size.x, high - 0.3 + KitWork.FOUNDATION, work.size.z * 0.86), KitWork.STONE
	)
	for side: float in [-1.0, 1.0]:
		work.dressed(
			Vector3(side * (work.size.x * 0.5 - 0.1), high * 0.5 + 0.04, 0.0),
			Vector3(0.2, high + 0.08, work.size.z * 0.9)
		)
		work.dressed(
			Vector3(side * 0.22, 0.12 + 0.02 * side, side * (work.size.z * 0.5 + 0.2)),
			Vector3(0.75, 0.26, 0.42), Basis(Vector3.UP, 0.05 * side), false
		)
		work.dressed(
			Vector3(-side * 0.2, 0.47, side * work.size.z * 0.5), Vector3(0.62, 0.13, 0.6),
			Basis(Vector3.UP, -0.04 * side), true, true
		)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.86
	by.burn = work.soot(0.35)
	by.box(
		Vector3(0.0, (high - 0.36 - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(work.size.x - 0.2, high - 0.36 + KitWork.FOUNDATION, work.size.z * 0.84)
	)
	work.dressed(
		Vector3(0.0, high - 0.34, 0.0), Vector3(work.size.x - 0.36, 0.1, work.size.z),
		Basis.IDENTITY, false, true
	)


## One rough post of a gateway, its hinge pins still in it.
static func _gate_stone(work: KitWork) -> void:
	work.fittings = KitWork.DRESSED
	var lean: Basis = Basis(Vector3.BACK, work.rng.randf_range(-0.04, 0.04))
	var down: float = 0.6
	var measure: Vector3 = Vector3(work.size.x, work.size.y + down, work.size.z)
	work.solid(lean * Vector3(0.0, (work.size.y - down) * 0.5, 0.0), measure, KitWork.STONE, lean)
	work.dressed(
		lean * Vector3(0.0, (work.size.y * 0.9 - down) * 0.5, 0.0),
		Vector3(measure.x, work.size.y * 0.9 + down, measure.z), lean, false
	)
	work.dressed(
		lean * Vector3(0.0, work.size.y * 0.93, 0.0),
		Vector3(measure.x * 0.78, work.size.y * 0.14, measure.z * 0.78), lean, false
	)
	for y: float in [0.3, 0.72]:
		work.iron(
			lean * Vector3(work.size.x * 0.46, work.size.y * y, 0.0),
			lean * Vector3(work.size.x * 0.5 + 0.09, work.size.y * y, 0.0), 0.05, 0.05, Vector3.UP,
			false
		)
