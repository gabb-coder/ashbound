class_name KitGables
extends RefCounted
## The ends of roofs that are gone: triangles of masonry on the eaves of a
## wall, `size` wide, high and thick. They stand on a wall and are therefore
## raised. The height is always that of the whole gable; how much of it is
## left is the module's.

const MODULES: Dictionary[StringName, Vector3] = {
	&"gable": Vector3(6.0, 3.4, 0.6), &"gable_cut": Vector3(6.0, 3.4, 0.6),
	&"gable_low": Vector3(6.0, 3.4, 0.6),
}
const RAISED: Array[StringName] = [&"gable", &"gable_cut", &"gable_low"]
## Share of its height each still has.
const LEFT: Dictionary[StringName, float] = {&"gable": 1.0, &"gable_cut": 0.6, &"gable_low": 0.3}
## How deep the solid that runs along each slope reaches in, m.
const SLOPE_DEPTH: float = 0.55
## The same for whoever sees it from far off, and how wide a row has to be to
## be made out there, m.
const PEAK_DEPTH: float = 1.1
const PEAK_WIDE: float = 1.9
const COPING: float = 0.1
## How far its faces go down behind the head of the wall, so that no light
## comes through between the two, m.
const INTO_WALL: float = 0.09
## And how far they go up into the coping, square to the slope, for the same
## reason: not quite through it, m.
const INTO_COPING: float = 0.065
## How far the bed of a slab that has gone comes up over the slope, and how
## thick it is, m.
const BED: Vector2 = Vector2(0.05, 0.2)


static func build(work: KitWork, module: StringName) -> void:
	var left: float = LEFT[module]
	var half: float = work.size.x * 0.5
	var rise: float = work.size.y
	var top: float = rise * left
	_solids(work, half, rise, top)
	work.reach(
		Vector3(0.0, top * 0.5, 0.0), Vector3(work.size.x + 0.3, top + 0.3, work.size.z + 0.2)
	)
	if not work.is_drawn:
		return
	_faces(work, half, rise, top)
	_slopes(work, half, rise, top, left < 1.0)
	if left < 1.0:
		_torn_top(work, half * (1.0 - left), top)
	else:
		work.dressed(
			Vector3(0.0, rise + 0.05, 0.0), Vector3(0.34, 0.4, work.size.z + 0.1), Basis.IDENTITY,
			false
		)


## One box along each slope, so that a round meets the slope and not a stair,
## and rows of them filling what is between.
static func _solids(work: KitWork, half: float, rise: float, top: float) -> void:
	var pitch: float = atan2(rise, half)
	var deep: float = minf(SLOPE_DEPTH, top * 0.6)
	var long: float = top / sin(pitch)
	# From far off the narrow rows under a peak are left out as too small, and
	# the slopes are so deep instead that no hole is left there.
	var is_whole: bool = top >= rise
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.BACK, -side * pitch)
		var middle: Vector3 = Vector3(side * (half - long * 0.5 * cos(pitch)), top * 0.5, 0.0)
		work.solid(
			middle - turn.y * deep * 0.5, Vector3(long - 0.1, deep, work.size.z), KitWork.STONE,
			turn
		)
		if is_whole:
			work.plains.append(ScenerySolid.make(
				Transform3D(turn, middle - turn.y * PEAK_DEPTH * 0.5),
				Vector3(long - 0.1, PEAK_DEPTH, work.size.z) * 0.5, KitWork.STONE
			))
	var rows: int = maxi(ceili(top * cos(pitch) / deep), 1)
	for row: int in rows:
		var low: float = top * row / rows
		var high: float = top * (row + 1) / rows
		var wide: float = half * (1.0 - high / rise) * 2.0
		if wide > 0.2:
			work.solid(
				Vector3(0.0, (low + high) * 0.5, 0.0), Vector3(wide, high - low, work.size.z),
				KitWork.STONE
			)
			if is_whole and wide > PEAK_WIDE:
				work.plains.append(work.solids[-1])


static func _faces(work: KitWork, half: float, rise: float, top: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.9
	by.ash = 0.0
	var rows: int = maxi(roundi(top / KitMasonry.PIECE.y), 1)
	var deep: float = work.size.z * 0.5
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 3.0
	var more: float = INTO_COPING / sin(atan2(rise, half))
	for row: int in rows:
		var low: float = top * row / rows if row > 0 else -INTO_WALL
		var high: float = top * (row + 1) / rows
		# As steep down there as over it, or it would leave a slit under the coping.
		var under: float = half * (1.0 - low / rise) + more
		var over: float = half * (1.0 - high / rise) + more
		var columns: int = maxi(roundi(under * 2.0 / 2.0), 1)
		for column: int in columns:
			var a: float = lerpf(-1.0, 1.0, float(column) / columns)
			var b: float = lerpf(-1.0, 1.0, float(column + 1) / columns)
			var singe: Vector4 = Vector4(
				work.soot(0.55 + 0.4 * high / rise), work.soot(0.55 + 0.4 * high / rise),
				work.soot(0.5 + 0.4 * low / rise), work.soot(0.5 + 0.4 * low / rise)
			)
			by.quad(
				Vector3(a * over, high, deep), Vector3(b * over, high, deep),
				Vector3(b * under, low, deep), Vector3(a * under, low, deep),
				uv + Vector2(a * over + half, rise - high), singe
			)
			by.quad(
				Vector3(b * over, high, -deep), Vector3(a * over, high, -deep),
				Vector3(a * under, low, -deep), Vector3(b * under, low, -deep),
				uv + Vector2(half - b * over + 1.3, rise - high + 0.7), singe
			)
	by.ash = work.ash


## Slabs up both slopes; where the peak has gone, the last of them with it.
static func _slopes(work: KitWork, half: float, rise: float, top: float, is_broken: bool) -> void:
	var pitch: float = atan2(rise, half)
	var long: float = top / sin(pitch)
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.BACK, -side * pitch)
		var along: float = 0.0
		while along < long - 0.05:
			var slab: float = minf(by.rng.randf_range(0.62, 0.9), long - along)
			var middle: float = along + slab * 0.5
			along += slab
			var at: Vector3 = Vector3(side * (half - middle * cos(pitch)), middle * sin(pitch), 0.0)
			if (is_broken and along > long * 0.7) or by.rng.randf() < 0.12:
				# Its slab has gone: the rough bed it lay in.
				work.stone(
					at + turn.y * (BED.x - BED.y * 0.5), Vector3(slab, BED.y, work.size.z + 0.03), turn
				)
				continue
			work.stone(
				at + turn.y * (COPING * 0.5 - 0.03),
				Vector3(slab * 0.98, COPING, work.size.z + 0.08),
				turn * Basis(Vector3.UP, by.rng.randf_range(-0.02, 0.02)), false, true
			)
		# The kneeler the slabs rest against.
		work.dressed(
			Vector3(side * (half - 0.1), 0.02, 0.0), Vector3(0.5, 0.26, work.size.z + 0.14),
			Basis.IDENTITY, false, true
		)


static func _torn_top(work: KitWork, half: float, top: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var x: float = -half
	while x < half - 0.05:
		var long: float = minf(by.rng.randf_range(0.28, 0.55), half - x)
		var tall: float = by.rng.randf_range(0.16, 0.26)
		work.stone(
			Vector3(x + long * 0.5, top + by.rng.randf_range(-0.09, 0.08) - tall * 0.4, 0.0),
			Vector3(long * 0.97, tall, work.size.z + 0.04),
			Basis(Vector3.UP, by.rng.randf_range(-0.05, 0.05))
		)
		x += long
