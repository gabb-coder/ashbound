class_name KitKiln
extends RefCounted
## A lime kiln: four drums of wall, each set back from the one below, and at
## its foot, toward +z, the arch the burnt lime was raked out of.

const MODULES: Dictionary[StringName, Vector3] = {&"kiln": Vector3(5.2, 7.2, 5.2)}
const RAISED: Array[StringName] = []
## One for each drum: with its corners and ledges it takes long enough.
const PARTS: Dictionary[StringName, int] = {&"kiln": 4}
## How wide each drum is and how much of the height it has, of the whole.
const DRUMS: Array[Vector2] = [
	Vector2(1.0, 0.34), Vector2(0.9, 0.27), Vector2(0.8, 0.22), Vector2(0.7, 0.17)
]
## The arch: wide, high, deep, m.
const ARCH: Vector3 = Vector3(1.5, 1.9, 1.3)
const LEDGE: float = 0.16


static func build(work: KitWork, _module: StringName) -> void:
	var is_drawn: bool = work.is_drawn
	var low: float = 0.0
	for index: int in DRUMS.size():
		var wide: Vector2 = Vector2(work.size.x, work.size.z) * DRUMS[index].x
		var high: float = low + work.size.y * DRUMS[index].y
		if index == 0:
			_foot_solids(work, wide, high)
		else:
			work.solid(
				Vector3(0.0, (low + high) * 0.5, 0.0), Vector3(wide.x, high - low, wide.y),
				KitWork.STONE
			)
		if is_drawn and work.part == index:
			_drum(work, wide, low, high, index)
		low = high
	# The arch is solid too, whichever part is drawn.
	work.is_drawn = is_drawn and work.part == 0
	KitDressings.arch(
		work, Vector3(0.0, 0.0, work.size.z * 0.5 - 0.22), Vector3(ARCH.x, ARCH.y, 0.6)
	)
	KitGround.bank(work, Vector3(0.0, 0.0, work.size.z * 0.5 - 0.1), Vector3(1.4, 0.28, 2.0))
	if work.is_drawn:
		_throat(work)
	work.is_drawn = is_drawn


## The lowest drum is solid all round the arch, not in it.
static func _foot_solids(work: KitWork, wide: Vector2, high: float) -> void:
	var side: float = (wide.x - ARCH.x) * 0.5
	var foot: float = -KitWork.FOUNDATION
	for at: float in [-1.0, 1.0]:
		work.solid(
			Vector3(at * (ARCH.x + side) * 0.5, (high + foot) * 0.5, 0.0),
			Vector3(side, high - foot, wide.y), KitWork.STONE
		)
	work.solid(
		Vector3(0.0, (high + foot) * 0.5, -ARCH.z * 0.5),
		Vector3(ARCH.x, high - foot, wide.y - ARCH.z), KitWork.STONE
	)
	work.solid(
		Vector3(0.0, (high + ARCH.y) * 0.5, 0.0), Vector3(ARCH.x, high - ARCH.y, wide.y),
		KitWork.STONE
	)


static func _drum(work: KitWork, wide: Vector2, low: float, high: float, index: int) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var half: Vector2 = wide * 0.5
	var foot: float = -KitWork.FOUNDATION if index == 0 else low
	var singe: Vector4 = Vector4.ONE * work.soot(0.3 + index * 0.35)
	singe.x += 0.1
	singe.y += 0.1
	for side: int in 4:
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		var along: float = half.x if side % 2 == 0 else half.y
		var out: float = half.y if side % 2 == 0 else half.x
		by = work.mesh(SceneryMaterials.MASONRY)
		by.tint = work.stone_tint * by.rng.randf_range(0.82, 0.92)
		by.ash = 0.0
		var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 3.0
		var spans: Array[Vector2] = [Vector2(-along, 0.0), Vector2(0.0, along)]
		if index == 0 and side == 0:
			spans = [Vector2(-along, -ARCH.x * 0.5), Vector2(ARCH.x * 0.5, along)]
			by.quad(
				Vector3(-ARCH.x * 0.5, high, out), Vector3(ARCH.x * 0.5, high, out),
				Vector3(ARCH.x * 0.5, ARCH.y - 0.08, out),
				Vector3(-ARCH.x * 0.5, ARCH.y - 0.08, out), uv, singe
			)
		for span: Vector2 in spans:
			by.quad(
				turn * Vector3(span.x, high, out), turn * Vector3(span.y, high, out),
				turn * Vector3(span.y, foot, out), turn * Vector3(span.x, foot, out),
				uv + Vector2(span.x + along, 0.0), singe
			)
		_ledge(work, turn, along, out, high)
	by = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.7
	by.quad(
		Vector3(-half.x, high, -half.y), Vector3(half.x, high, -half.y),
		Vector3(half.x, high, half.y), Vector3(-half.x, high, half.y)
	)
	# Its corners are dressed.
	for corner: int in 4:
		var y: float = maxf(foot, -0.1)
		var is_long: bool = corner % 2 == 0
		var turn: Basis = Basis(Vector3.UP, corner * PI * 0.5)
		while y < high - LEDGE - 0.05:
			var tall: float = minf(by.rng.randf_range(0.28, 0.38), high - LEDGE - y)
			var long: Vector2 = Vector2(0.62, 0.34) if is_long else Vector2(0.34, 0.62)
			work.dressed(
				turn * Vector3(
					half.x + 0.02 - long.x * 0.5, y + tall * 0.5, half.y + 0.02 - long.y * 0.5
				),
				Vector3(long.x, tall - 0.012, long.y), turn, false
			)
			is_long = not is_long
			y += tall


## The course that caps a drum, a little proud; some of it is gone.
static func _ledge(work: KitWork, turn: Basis, along: float, out: float, high: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var x: float = -along
	while x < along - 0.05:
		var long: float = minf(by.rng.randf_range(0.4, 0.75), along - x)
		if by.rng.randf() > 0.1:
			work.stone(
				turn * Vector3(x + long * 0.5, high - LEDGE * 0.4, out - 0.16),
				Vector3(long * 0.98, LEDGE, 0.44),
				turn * Basis(Vector3.UP, by.rng.randf_range(-0.03, 0.03))
			)
		x += long


## The black hole behind the arch.
static func _throat(work: KitWork) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.4
	by.ash = 0.0
	var front: float = work.size.z * 0.5
	var back: float = front - ARCH.z
	var half: float = ARCH.x * 0.5
	var top: float = ARCH.y
	var singe: Vector4 = Vector4(1.0, 0.95, 0.6, 0.9)
	by.quad(
		Vector3(-half, top, back), Vector3(half, top, back), Vector3(half, -0.3, back),
		Vector3(-half, -0.3, back), Vector2.ZERO, Vector4(1.0, 1.0, 0.9, 0.9)
	)
	by.quad(
		Vector3(-half, top, front), Vector3(-half, top, back), Vector3(-half, -0.3, back),
		Vector3(-half, -0.3, front), Vector2(0.4, 0.0), Vector4(singe.y, 1.0, 0.9, 0.5)
	)
	by.quad(
		Vector3(half, top, back), Vector3(half, top, front), Vector3(half, -0.3, front),
		Vector3(half, -0.3, back), Vector2(1.4, 0.0), Vector4(1.0, singe.y, 0.5, 0.9)
	)
	by.quad(
		Vector3(-half, top, front), Vector3(half, top, front), Vector3(half, top, back),
		Vector3(-half, top, back), Vector2(0.7, 1.0), Vector4.ONE
	)
