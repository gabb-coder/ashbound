class_name KitHamletTowers
extends RefCounted
## What is seen of a hamlet first: the tower of a windmill whose cap and most
## of whose sails are gone. Eight-sided, each band of it set in a little from
## the one below, so that a few boxes are as solid as it looks.

const MODULES: Dictionary[StringName, Vector3] = {
	&"mill_tower": Vector3(6.4, 10.8, 6.4), &"mill_sails": Vector3(8.6, 8.6, 0.5),
	&"mill_cap": Vector3(4.8, 1.8, 4.8),
}
const RAISED: Array[StringName] = [&"mill_sails", &"mill_cap"]
const PARTS: Dictionary[StringName, int] = {&"mill_tower": 4}
const SIDES: int = 8
const BANDS: int = 4
## How wide its top is, of its foot.
const TAPER: float = 0.76


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"mill_tower": _tower(work)
		&"mill_sails": _sails(work)
		&"mill_cap": _cap(work)


static func _tower(work: KitWork) -> void:
	var tall: float = work.size.y / BANDS
	var paint: Color = KitHamletJoinery.PAINTS[work.shape % KitHamletJoinery.PAINTS.size()]
	for band: int in BANDS:
		var low: float = band * tall
		var under: float = work.size.x * 0.5 * lerpf(1.0, TAPER, float(band) / BANDS)
		var over: float = work.size.x * 0.5 * lerpf(1.0, TAPER, float(band + 1) / BANDS)
		var foot: float = -KitWork.FOUNDATION if band == 0 else low
		var out: float = (under + over) * 0.5
		var wide: float = out * 2.0 * tan(PI / SIDES)
		for pair: int in SIDES / 2:
			work.solid(
				Vector3(0.0, (foot + low + tall) * 0.5, 0.0),
				Vector3(wide, low + tall - foot, out * 2.0), KitWork.STONE,
				Basis(Vector3.UP, pair * TAU / SIDES)
			)
		# No further out than its upper edge, or it would shade what leans in there.
		var shape: float = over * 2.0 * KitHamletStump.SQUARE
		for turned: float in [PI / SIDES, PI * 3.0 / SIDES]:
			work.plains.append(ScenerySolid.make(
				Transform3D(Basis(Vector3.UP, turned), Vector3(0.0, (foot + low + tall) * 0.5, 0.0)),
				Vector3(shape, low + tall - foot, shape) * 0.5, KitWork.STONE
			))
		if work.is_drawn and work.part == band:
			for side: int in SIDES:
				_side(work, side, band, Vector4(under, over, low, low + tall), foot, paint)
	if work.is_drawn and work.part == BANDS - 1:
		_ring(work, work.size.x * 0.5 * TAPER)


## One of the eight faces of a band: `measures`: how far out it is below and
## above, and from where to where it goes up.
static func _side(
	work: KitWork, side: int, band: int, measures: Vector4, foot: float, paint: Color
) -> void:
	var turn: Basis = Basis(Vector3.UP, side * TAU / SIDES)
	var half: float = tan(PI / SIDES)
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.ash = 0.0
	by.tint = work.stone_tint * by.rng.randf_range(0.84, 0.9)
	var top: float = work.soot(measures.w / work.size.y)
	var low: float = work.soot(measures.z / work.size.y)
	var lean: float = (measures.x - measures.y) / (measures.w - measures.z)
	var out: float = measures.x + lean * (measures.z - foot)
	by.quad(
		turn * Vector3(-half * measures.y, measures.w, measures.y),
		turn * Vector3(half * measures.y, measures.w, measures.y),
		turn * Vector3(half * out, foot, out), turn * Vector3(-half * out, foot, out),
		Vector2(side * 2.4, -measures.w), Vector4(top, top, low, low)
	)
	var is_door: bool = band == 0 and side == 0
	if not is_door and (side * 3 + band * 5 + work.shape) % 8 > 1:
		return
	# A small window or the door stands upright in the leaning wall.
	var wide: float = 1.15 if is_door else 0.7
	var high: float = 2.2 if is_door else 0.95
	var up: float = 0.0 if is_door else measures.z + 1.1
	var share: float = (up + high * 0.5 - measures.z) / (measures.w - measures.z)
	var at: float = lerpf(measures.x, measures.y, share)
	var frame: Transform3D = Transform3D(turn, turn * Vector3(0.0, 0.0, at))
	var gap: Rect2 = Rect2(-wide * 0.5, up, wide, high)
	KitHamletJoinery.dressings(work, frame, gap, -0.08, 0.26, is_door)
	KitHamletJoinery.shut(work, frame, gap, paint, is_door)


## The broken ring of stones the cap ran round on.
static func _ring(work: KitWork, out: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.3
	var y: float = work.size.y - 0.02
	var points: Array[Vector3] = []
	var reach: float = out / cos(PI / SIDES)
	for side: int in SIDES:
		var way: Vector2 = Vector2.from_angle((side + 0.5) * TAU / SIDES) * reach
		points.append(Vector3(way.x, y, way.y))
	for piece: int in [1, 3, 5]:
		by.quad(points[0], points[piece], points[piece + 1], points[(piece + 2) % SIDES])
	for side: int in SIDES:
		var turn: Basis = Basis(Vector3.UP, side * TAU / SIDES)
		var half: float = tan(PI / SIDES) * out
		for index: int in 3:
			if by.rng.randf() < 0.2:
				continue
			var tall: float = by.rng.randf_range(0.16, 0.34)
			work.stone(
				turn * Vector3((index - 1) * half * 0.66, y - 0.08 + tall * 0.2, out - 0.24),
				Vector3(half * 0.63, tall, 0.55), turn * Basis(Vector3.UP, by.rng.randf_range(-0.05, 0.05))
			)


## Two whips crossed on the end of the windshaft, which goes in toward -z:
## one still has some of its lattice, the others are broken off.
static func _sails(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var middle: Vector3 = Vector3(0.0, half, 0.0)
	work.fittings = SceneryMaterials.TIMBER
	work.beam(middle + Vector3(0.0, 0.0, -1.5), middle + Vector3(0.0, 0.0, 0.3), 0.42, 0.42)
	var lean: float = work.rng.randf_range(0.2, 0.7)
	var whole: int = work.rng.randi() % 4
	for arm: int in 4:
		var turn: Basis = Basis(Vector3.BACK, lean + arm * PI * 0.5)
		var long: float = half * 0.97
		if arm != whole:
			long *= [0.72, 0.3, 0.5][posmod(arm - whole, 4) - 1]
		work.beam(
			middle + turn.y * 0.1, middle + turn.y * long, 0.2, 0.16, turn.x,
			Vector2(-1.0, -1.0 if arm == whole else 0.9)
		)
		work.plain(middle, middle + turn.y * long, 0.24, KitWork.WOOD)
		if arm != whole and posmod(arm - whole, 4) != 1:
			continue
		var wide: float = 1.15
		var slats: int = 9 if arm == whole else 5
		for slat: int in slats:
			var out: float = lerpf(1.1, long - 0.15, float(slat) / (slats - 1))
			if work.rng.randf() < 0.2:
				continue
			work.beam(
				middle + turn.y * out - turn.x * 0.1,
				middle + turn.y * out + turn.x * wide * work.rng.randf_range(0.6, 1.0), 0.06, 0.05,
				turn.y
			)
		work.beam(
			middle + turn.y * 1.1 + turn.x * wide * 0.55,
			middle + turn.y * (long - 0.2) + turn.x * wide * 0.55, 0.06, 0.05, turn.x
		)


## What is left of the boat-shaped cap: its ribs, and boards on one side.
static func _cap(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for index: int in 5:
		var z: float = lerpf(-half.z + 0.3, half.z - 0.3, index / 4.0)
		var high: float = work.size.y * (1.0 - 0.35 * absf(index - 2.0) / 2.0)
		for side: float in [-1.0, 1.0]:
			if side > 0.0 and work.rng.randf() < 0.45:
				continue
			work.beam(
				Vector3(side * half.x * 0.9, 0.0, z), Vector3(side * half.x * 0.62, high * 0.72, z),
				0.12, 0.12, Vector3.BACK
			)
			work.beam(
				Vector3(side * half.x * 0.62, high * 0.72, z), Vector3(0.0, high, z), 0.12, 0.12,
				Vector3.BACK
			)
	for board: int in 4:
		var share: float = (board + 0.5) / 5.0
		var from: Vector3 = Vector3(-half.x * lerpf(0.94, 0.68, share), share * work.size.y * 0.72, 0.0)
		work.beam(
			from + Vector3(0.0, 0.0, -half.z * 0.8),
			from + Vector3(0.0, 0.0, half.z * work.rng.randf_range(0.2, 0.8)), 0.24, 0.05,
			Vector3(0.36, 1.0, 0.0).normalized()
		)
