class_name KitWorksCovered
extends RefCounted
## Goods of the works yard that wait under a tarred sheet: thrown over an
## uneven load and roped down, so that it stands up in points over the corners
## of what is under it and hangs between them. The wind has had it back at one
## end and torn it along one side, and shows what is there. Two boxes: the high
## part as high as nobody climbs, the low one as low as an animal reaches.

const MODULES: Dictionary[StringName, Vector3] = {
	&"covered_stack": Vector3(4.2, 2.9, 2.3),
}
## Tarred cloth, new and old: grey-green, black, bleached. The photo it is a
## factor on is a warm one, so they look bluer here than they come out; the
## black is browner than black, or the sky would make it navy in shade.
const CANVAS: Array[Color] = [
	Color(0.27, 0.35, 0.4), Color(0.26, 0.275, 0.275), Color(0.37, 0.45, 0.52),
]
## How deep the folds are at the hem, m, and what the light loses in them.
const FOLDS_IN: float = 0.17
const FOLDS_DARK: float = 0.55
## The share of its length that is still covered, and how high the rest is, m.
const COVERED: float = 0.66
const LOW: float = 0.95
## Points of the sheet along it, and across it down one side and over the top.
const ALONG: int = 13
const DOWN: int = 4
const OVER: int = 6
## How fast it falls away from a corner that holds it up, and how far it may
## hang below the highest of them, m.
const FALL: float = 0.3
const MOST_SAG: float = 0.42
## The load stands this far in from the sheet's fullest folds, m.
const HANGS_IN: float = 0.24
## How wide the lengths are that it is sewn from, m.
const WIDTH: float = 0.92
const ROPES: PackedFloat32Array = [0.1, 0.5, 0.86]


## Where the load holds the sheet up: x and z of its corners and how high.
class Load:
	var corners: PackedVector3Array = PackedVector3Array()
	var least: float

	func height(x: float, z: float) -> float:
		var high: float = least
		for corner: Vector3 in corners:
			var off: float = Vector2(x - corner.x, z - corner.z).length()
			high = maxf(high, corner.y - FALL * pow(off, 0.75))
		return high


static func build(work: KitWork, _module: StringName) -> void:
	var size: Vector3 = work.size
	var split: float = size.x * (COVERED - 0.5)
	work.solid(
		Vector3((split - size.x * 0.5) * 0.5, size.y * 0.5, 0.0),
		Vector3(size.x * COVERED, size.y, size.z), KitWork.WOOD
	)
	work.solid(
		Vector3((split + size.x * 0.5) * 0.5, LOW * 0.5, 0.0),
		Vector3(size.x * (1.0 - COVERED), LOW, size.z), KitWork.WOOD
	)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.18)
	if not work.is_drawn:
		return
	var rng: RandomNumberGenerator = work.mesh(SceneryMaterials.TIMBER).rng
	var under: Load = Load.new()
	under.least = size.y - MOST_SAG
	var from: float = -size.x * 0.5
	for column: int in 3:
		var x: float = lerpf(from + 0.12, split - 0.14, column / 2.0)
		for side: float in [-1.0, 1.0]:
			under.corners.append(Vector3(
				x + rng.randf_range(-0.1, 0.1), size.y - 0.015 - rng.randf_range(0.0, 0.3),
				side * (size.z * 0.5 - rng.randf_range(0.1, 0.34))
			))
	under.corners[rng.randi() % 6].y = size.y - 0.015
	_load(work, split)
	_sheet(work, under, from, split)
	_low_end(work, split)


## What is under it, as far as it is seen: crates, whichever is behind.
static func _load(work: KitWork, split: float) -> void:
	var size: Vector3 = work.size
	var long: float = size.x * COVERED - 0.16
	var one: Vector3 = Vector3(long / 3.0, (size.y - MOST_SAG - 0.04) / 3.0, size.z * 0.5 - HANGS_IN)
	for index: int in 18:
		var column: int = index % 3
		var side: float = -1.0 if index / 3 % 2 == 0 else 1.0
		# Behind the sheet nobody sees one.
		if column == 0 or column == 1 and side < 0.0:
			continue
		KitWorksGoods.crate(work, Vector3(
			split - 0.08 - (2.5 - column) * one.x, index / 6 * one.y, side * one.z * 0.5
		), one - Vector3(0.03, 0.0, 0.03))


static func _sheet(work: KitWork, under: Load, from: float, split: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	var canvas: Color = CANVAS[work.shape % CANVAS.size()]
	by.tint = canvas
	by.ash = work.ash * 0.35
	by.burn = 0.0
	var first: int = by.corner_count()
	var half: float = work.size.z * 0.5 - 0.025
	var torn: float = by.rng.randf_range(0.56, 0.8)
	var phase: float = by.rng.randf() * TAU
	var rows: Array[PackedVector3Array] = []
	for row: int in DOWN * 2 + OVER + 1:
		rows.append(PackedVector3Array())
	for column: int in ALONG + 1:
		var share: float = float(column) / ALONG
		var x: float = lerpf(from + 0.02, split, share)
		var ragged: float = by.rng.randf_range(-0.14, 0.1) if column == ALONG else 0.0
		# Drawn in where a rope goes over, full between two.
		var rope: float = INF
		for at: float in ROPES:
			rope = minf(rope, absf(share - at))
		var full: float = smoothstep(0.02, 0.16, rope)
		for row: int in rows.size():
			var side: float = -1.0 if row < DOWN else 1.0
			var point: Vector3
			if row >= DOWN and row <= DOWN + OVER:
				var z: float = ((row - DOWN) / float(OVER) * 2.0 - 1.0) * (half - 0.05)
				point = Vector3(x + ragged, under.height(x, z) - 0.02 * (1.0 - full), z)
			else:
				var low: float = (DOWN - row if row < DOWN else row - DOWN - OVER) / float(DOWN)
				var top: float = under.height(x, side * (half - 0.05))
				var hem: float = by.rng.randf_range(0.1, 0.34)
				if side > 0.0:
					# Torn from here to the open end, and hanging in strips.
					var up: float = smoothstep(torn - 0.12, torn + 0.2, share)
					hem = lerpf(hem, by.rng.randf_range(1.35, 2.05), up)
				var fold: float = _fold(x, phase, side)
				var out: float = half - 0.05 + 0.05 * full * sin(low * PI) - FOLDS_IN * low * (
					0.5 - 0.5 * fold
				) - 0.05 * (1.0 - full)
				point = Vector3(x + ragged * (1.0 - low), lerpf(top, hem, low), side * out)
			rows[row].append(point)
	by.skin(rows, true)
	_end_flap(by, under, from, half)
	# Tar has run in it and the wet has stood at its foot; its ridges are bleached.
	by.shade(first, func(at: Vector3) -> float:
		var runs: float = sin(at.x * 5.1 + phase) * sin(at.x * 2.3 + at.z * 3.1 - phase)
		# Lengths of cloth sewn together, some newer than others.
		var length: float = sin(floorf(at.x / WIDTH + phase) * 12.7) * 0.16
		var foot: float = lerpf(0.5, 1.0, smoothstep(0.1, 1.1, at.y))
		var ridge: float = smoothstep(under.least + 0.1, work.size.y, at.y) * 0.45
		# Between two folds less of the sky is seen, and the tar has worn off a crest.
		var hangs: float = 1.0 - smoothstep(under.least - 0.5, under.least + 0.1, at.y)
		var fold: float = FOLDS_DARK * hangs * _fold(at.x, phase, signf(at.z))
		return clampf((0.86 + 0.34 * runs + length + fold) * foot + ridge, 0.3, 1.6)
	)
	_ropes(work, under, from, split, half)


## How far out the sheet stands at `x` where it hangs, about -1 to 1.
static func _fold(x: float, phase: float, side: float) -> float:
	return sin(x * 5.9 + phase + side) * 0.65 + sin(x * 10.7 - phase) * 0.35


## The closed end, tucked in like a parcel: from the hem up.
static func _end_flap(by: KitMesh, under: Load, from: float, half: float) -> void:
	const FOLDS: int = 9
	var rows: Array[PackedVector3Array] = []
	for row: int in 4:
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in FOLDS + 1:
			var share: float = float(column) / FOLDS * 2.0 - 1.0
			var z: float = share * (half - 0.05)
			var top: float = under.height(from + 0.02, z) - 0.01
			var deep: float = 0.07 * (1.0 - row / 3.0) * (0.5 + 0.5 * sin(column * 2.6))
			var hem: float = 0.22 + 0.12 * sin(column * 1.7)
			points.append(Vector3(from + 0.02 + deep, lerpf(hem, top, row / 3.0), -z))
		rows.append(points)
	by.skin(rows, true)


static func _ropes(work: KitWork, under: Load, from: float, split: float, half: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.burn = 0.0
	for index: int in ROPES.size():
		var x: float = lerpf(from + 0.02, split, ROPES[index])
		by.tint = KitWorksGoods.ROPE * by.rng.randf_range(0.55, 0.8)
		var path: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		var slant: float = by.rng.randf_range(-0.12, 0.12)
		for step: int in 10:
			var across: float = clampf((step - 4.5) / 3.0, -1.0, 1.0)
			var low: float = maxf(absf(step - 4.5) - 3.5, 0.0)
			var z: float = across * (half - 0.04)
			var y: float = under.height(x, z) + 0.012
			path.append(Vector3(
				x + slant * across, y if low == 0.0 else 0.12, z + signf(across) * (
					0.03 if low == 0.0 else 0.06
				)
			))
			radii.append(0.017)
		by.tube(path, radii, 3)


## Where it blew back: what stood lower than the rest, in the open.
static func _low_end(work: KitWork, split: float) -> void:
	var size: Vector3 = work.size
	var wide: float = size.x * 0.5 - split
	var middle: float = split + wide * 0.5
	var rng: RandomNumberGenerator = work.mesh(SceneryMaterials.TIMBER).rng
	match work.shape % 3:
		0:
			for index: int in 6:
				KitWorksGoods.barrel(work, Vector3(
					split + (index % 2 + 0.5) * wide * 0.5, 0.0, (index / 2 - 1) * size.z * 0.325
				), rng.randf_range(0.86, LOW), wide * 0.245)
		1:
			KitWorksGoods.crate(
				work, Vector3(middle, 0.0, -size.z * 0.25), Vector3(wide - 0.04, LOW, 1.08), 0.0, true
			)
			KitWorksGoods.crate(
				work, Vector3(middle + 0.02, 0.0, size.z * 0.28), Vector3(wide - 0.1, 0.8, 0.96), 0.04
			)
			KitWorksGoods.coil(work, Vector3(middle, 0.8, size.z * 0.28), 0.12, 0.3)
		2:
			for index: int in 6:
				var by: KitMesh = work.mesh(KitWork.DRESSED)
				by.tint = KitWorksTram.FRESH * by.rng.randf_range(0.62, 0.95)
				by.burn = 0.0
				KitWorksStone.block(by, Transform3D(
					Basis(Vector3.UP, by.rng.randf_range(-0.03, 0.03)), Vector3(
						middle, (index / 2 + 0.5) * LOW / 3.0, (index % 2 - 0.5) * size.z * 0.5
					)
				), Vector3(wide - by.rng.randf_range(0.02, 0.18), LOW / 3.0 - 0.02, size.z * 0.49))
