class_name KitLinesTram
extends RefCounted
## The quarries' tramway as it lies on the ground: lengths of narrow track,
## whole, torn up or gone but for the sleepers, the buffers at its end, the
## stand it took water at. The line runs along x.

const LENGTH: float = 4.1
const MODULES: Dictionary[StringName, Vector3] = {
	&"tram_track": Vector3(LENGTH, 0.28, 2.6), &"tram_track_torn": Vector3(LENGTH, 0.28, 2.6),
	&"tram_sleepers": Vector3(LENGTH, 0.28, 2.6), &"tram_deck": Vector3(LENGTH, 0.28, 1.6),
	&"rail_hanging": Vector3(3.2, 1.4, 1.1),
	&"line_buffers": Vector3(1.3, 1.0, 1.9), &"water_stand": Vector3(2.6, 5.4, 2.6),
}
const RAISED: Array[StringName] = [&"rail_hanging"]
## Between the two rails, m, and how high their heads are.
const GAUGE: float = 0.9
const RAIL_TOP: float = 0.27
const SLEEPERS: int = 6
## The photographed rust is a fresh orange. This has stood in ash and soot for
## years, and a tank on a hill is seen from half a kilometre.
const OLD_IRON: Color = Color(0.46, 0.44, 0.43)
const CINDER: Color = Color(0.42, 0.39, 0.36)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"tram_track":
			_ballast(work)
			_sleepers(work, 0.06)
			_rails(work, 0)
		&"tram_track_torn":
			_ballast(work)
			_sleepers(work, 0.2)
			_rails(work, 1 + work.shape % 2)
		&"tram_sleepers":
			_ballast(work)
			_sleepers(work, 0.3)
		&"tram_deck":
			_sleepers(work, 0.1)
			_rails(work, 0)
		&"rail_hanging": _hanging(work)
		&"line_buffers": _buffers(work)
		&"water_stand": _water_stand(work)


## A low bank of broken stone, its sides going down into the ground.
static func _ballast(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var out: float = work.size.z * 0.5
	work.reach(Vector3(0.0, 0.1, 0.0), Vector3(work.size.x, 0.36, work.size.z))
	work.plains.append(
		ScenerySolid.make(
			Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)),
			Vector3(half, 0.14, out * 0.8), KitWork.STONE
		)
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = CINDER
	by.ash = work.ash * 0.75
	var rows: Array[PackedVector3Array] = []
	for edge: Vector2 in [
		Vector2(-out, -0.42), Vector2(-out * 0.66, 0.09), Vector2(0.0, 0.13),
		Vector2(out * 0.66, 0.09), Vector2(out, -0.42),
	]:
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in 3:
			var x: float = lerpf(-half, half, column / 2.0)
			var stray: float = by.rng.randf_range(-0.1, 0.1) if column == 1 else 0.0
			row.append(Vector3(x, edge.y, edge.x * (1.0 + stray * absf(edge.x))))
		rows.append(row)
	by.skin(rows)
	for stone: int in 9:
		var side: float = -1.0 if stone % 2 == 0 else 1.0
		var long: float = by.rng.randf_range(0.1, 0.24)
		work.stone(
			Vector3(by.rng.randf_range(-half, half) * 0.92, 0.03, side * by.rng.randf_range(0.8, 1.1)),
			Vector3(long, long * 0.6, long * 0.8), Basis(Vector3.UP, by.rng.randf() * TAU)
		)


static func _sleepers(work: KitWork, missing: float) -> void:
	for index: int in SLEEPERS:
		if work.rng.randf() < missing:
			continue
		var x: float = ((index + 0.5) / SLEEPERS - 0.5) * work.size.x
		var skew: float = work.rng.randf_range(-0.05, 0.05) * (3.0 if missing > 0.25 else 1.0)
		var turn: Basis = Basis(Vector3.UP, skew)
		var off: Vector3 = Vector3(x, 0.11, work.rng.randf_range(-0.04, 0.04))
		work.beam(
			off - turn.z * 0.74, off + turn.z * 0.74, 0.23, 0.14, turn.x, Vector2(-1.0, -1.0), false
		)


## Both rails, or with one of them (`torn` 1 or 2) sprung from its chairs.
static func _rails(work: KitWork, torn: int) -> void:
	var half: float = work.size.x * 0.5
	for rail: int in 2:
		var z: float = (rail - 0.5) * GAUGE
		var ends: Array[Vector3] = [Vector3(-half, 0.0, z), Vector3(half, 0.0, z)]
		if torn == rail + 1:
			ends = [Vector3(-half, 0.0, z), Vector3(half * 0.62, -0.03, z * 2.1)]
		_bar(work, ends, RAIL_TOP - 0.03, 0.06, 0.06, 0.4)
		_bar(work, ends, RAIL_TOP - 0.1, 0.1, 0.022, 0.0)


static func _bar(
	work: KitWork, ends: Array[Vector3], y: float, high: float, thick: float, gloss: float
) -> void:
	var from: Vector3 = ends[0] + Vector3.UP * y
	var to: Vector3 = ends[1] + Vector3.UP * y
	var way: Vector3 = to - from
	work.reach((from + to) * 0.5, Vector3(way.length(), high, 0.08 + absf(way.z)))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.ash = work.ash * 0.3
	by.gloss = gloss
	by.tint = OLD_IRON
	by.box(
		(from + to) * 0.5, Vector3(way.length(), high, thick),
		Basis(Vector3.UP, atan2(-way.z, way.x))
	)


## Where the arch under it fell the track still reaches out, bent down by its
## own weight, a sleeper or two in its chairs. Its foot is where it leaves the
## masonry; it goes along +x.
static func _hanging(work: KitWork) -> void:
	for rail: int in 2:
		var z: float = (rail - 0.5) * GAUGE
		var long: float = work.size.x * work.rng.randf_range(0.6, 1.0)
		var from: Vector3 = Vector3(-0.4, RAIL_TOP - 0.05, z)
		for part: int in 3:
			var share: float = (part + 1) / 3.0
			var to: Vector3 = Vector3(
				long * share, RAIL_TOP - 0.05 - work.size.y * share * share * long / work.size.x, z
			)
			work.iron(from, to, 0.07, 0.1, Vector3.BACK)
			from = to
	for index: int in 2:
		var x: float = 0.35 + index * 0.72
		var y: float = 0.08 - work.size.y * pow(x / work.size.x, 2.0)
		work.beam(Vector3(x, y, -0.7), Vector3(x + 0.06, y - 0.05, 0.74), 0.22, 0.13)


## Two posts with a baulk across, shored from behind (+x).
static func _buffers(work: KitWork) -> void:
	for side: float in [-1.0, 1.0]:
		var z: float = side * GAUGE * 0.5
		work.beam(Vector3(0.0, -0.4, z), Vector3(0.0, 0.94, z), 0.24, 0.24)
		work.beam(Vector3(0.62, 0.0, z), Vector3(0.05, 0.76, z), 0.18, 0.18, Vector3.BACK)
	work.beam(Vector3(-0.16, 0.72, -0.92), Vector3(-0.16, 0.72, 0.92), 0.34, 0.2, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		work.iron(
			Vector3(-0.27, 0.72, side * 0.5 - 0.15), Vector3(-0.27, 0.72, side * 0.5 + 0.15), 0.3,
			0.05, Vector3.UP
		)


## A tank on four legs with a spout that swung out over the line (toward -z).
static func _water_stand(work: KitWork) -> void:
	var half: Vector2 = Vector2(work.size.x, work.size.z) * 0.5
	var bed: float = work.size.y - 1.75
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot: Vector3 = Vector3(corner.x * half.x * 0.96, 0.0, corner.y * half.y * 0.96)
		work.beam(
			foot - Vector3.UP * 0.25, Vector3(foot.x * 0.8, bed, foot.z * 0.8), 0.22, 0.22
		)
		work.dressed(foot + Vector3.UP * 0.1, Vector3(0.7, 0.86, 0.7))
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half.x * 0.96, bed, side * half.y * 0.7),
			Vector3(half.x * 0.96, bed, side * half.y * 0.7), 0.24, 0.24, Vector3.BACK
		)
		work.beam(
			Vector3(side * half.x * 0.86, 2.5, -half.y * 0.86),
			Vector3(side * half.x * 0.8, bed - 0.1, half.y * 0.8), 0.12, 0.1, Vector3.RIGHT
		)
	var tank: Vector3 = Vector3(work.size.x * 0.86, 1.5, work.size.z * 0.8)
	var middle: Vector3 = Vector3(0.0, bed + 0.1 + tank.y * 0.5, 0.0)
	work.solid(middle, tank, KitWork.METAL)
	if work.is_drawn:
		var by: KitMesh = work.mesh(SceneryMaterials.IRON)
		by.tint = OLD_IRON
		by.box(middle, tank, Basis.IDENTITY, KitMesh.Cut.SHARP, true)
	for y: float in [0.06, tank.y - 0.06]:
		for side: float in [-1.0, 1.0]:
			work.iron(
				Vector3(-tank.x * 0.5 - 0.05, bed + 0.1 + y, side * tank.z * 0.5),
				Vector3(tank.x * 0.5 + 0.05, bed + 0.1 + y, side * tank.z * 0.5), 0.12, 0.1,
				Vector3.UP
			)
	var pipe: Vector3 = Vector3(0.0, bed + 0.2, -tank.z * 0.5)
	work.pole(
		pipe, pipe + Vector3(0.0, -0.5, -1.1), 0.1, 0.1, Vector2(0.1, 0.1), true,
		SceneryMaterials.IRON, 7
	)
	work.pole(
		pipe + Vector3(0.0, -0.5, -1.1), pipe + Vector3(0.02, -1.25, -1.16), 0.11, 0.09,
		Vector2(0.4, 0.6), true, SceneryMaterials.TIMBER, 7
	)
