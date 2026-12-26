class_name KitRubble
extends RefCounted
## Stone that has come down, or was only ever heaped: strips and heaps of
## rubble, a field wall that fell over, a cairn.

const MODULES: Dictionary[StringName, Vector3] = {
	&"field_wall_tumbled": Vector3(4.0, 0.3, 1.3), &"cairn_pile": Vector3(1.9, 1.7, 1.9),
	&"rubble": Vector3(2.4, 0.3, 1.8), &"skirt": Vector3(4.0, 0.28, 0.9),
	&"fallen_stones": Vector3(2.0, 0.24, 0.7),
	&"rubble_heap": Vector3(2.6, 0.9, 2.2),
}
const RAISED: Array[StringName] = []
## Loose slopes: what is solid of them keeps within their round sides.
const SOFT: Array[StringName] = [&"rubble_heap"]
## A stone of a heap to so much ground, m2.
const STONE_TO: float = 0.085
## So many stones lie together at the foot of a wall.
const FALLEN: int = 4

## About how high the stones of a cairn are, m.
const CAIRN_COURSE: float = 0.36
## A cairn from far off: how wide each of its parts is, and from where to where
## it goes up, as shares of its width and its height.
const CAIRN_FAR: Array[Vector3] = [
	Vector3(0.74, 0.0, 0.5), Vector3(0.48, 0.5, 1.05),
]


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"field_wall_tumbled", &"skirt", &"rubble": strewn(work, Vector3.ZERO, work.size)
		&"fallen_stones": _fallen(work)
		&"cairn_pile": _cairn(work)
		&"rubble_heap": heap(work, Vector3.ZERO, work.size)


## A few squared stones that dropped off a wall and lie along its foot, half in
## the ash. There are many of these: they are plain blocks.
static func _fallen(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	for index: int in FALLEN:
		by.tint = work.stone_tint * by.rng.randf_range(0.6, 0.95)
		by.burn = work.burn * by.rng.randf_range(0.0, 0.5)
		var stone: Vector3 = Vector3(
			by.rng.randf_range(0.2, 0.46), by.rng.randf_range(0.7, 1.0) * work.size.y,
			by.rng.randf_range(0.18, 0.34)
		)
		var x: float = ((index + by.rng.randf_range(0.2, 0.8)) / FALLEN - 0.5) * 0.76
		by.box(
			Vector3(
				x * work.size.x, stone.y * by.rng.randf_range(0.12, 0.3),
				by.rng.randf_range(-0.2, 0.2) * work.size.z
			), stone,
			Basis.from_euler(Vector3(
				by.rng.randf_range(-0.3, 0.3), by.rng.randf() * TAU, by.rng.randf_range(-0.3, 0.3)
			)), KitMesh.Cut.SHARP, false, KitPhoto.stone(by.rng)
		)


static func _cairn(work: KitWork) -> void:
	var wide: float = work.size.x
	var layers: int = 5
	# Its boxes alone are so small that from afar it would lose its top.
	for part: Vector3 in CAIRN_FAR:
		var measure: Vector3 = Vector3(wide * part.x, work.size.y * (part.z - part.y), wide * part.x)
		work.plains.append(ScenerySolid.make(
			Transform3D(Basis.IDENTITY, Vector3.UP * work.size.y * (part.y + part.z) * 0.5),
			measure * 0.5, KitWork.STONE
		))
	for layer: int in layers:
		var share: float = float(layer) / layers
		var round_it: float = _cairn_round(wide, share) * 0.88
		for turn: float in [0.0, PI * 0.25]:
			work.solid(
				Vector3.UP * (share + 0.5 / layers) * work.size.y,
				Vector3(round_it, work.size.y / layers, round_it), KitWork.STONE,
				Basis(Vector3.UP, turn)
			)
	var courses: int = maxi(layers, roundi(work.size.y / CAIRN_COURSE))
	for course: int in courses:
		var share: float = float(course) / courses
		_cairn_course(work, _cairn_round(wide, share), share, work.size.y / courses)
	work.stone(
		Vector3(0.05, work.size.y - 0.02, 0.0), Vector3(0.42, 0.2, 0.36), Basis(Vector3.UP, 0.6),
		false, true
	)


## How far a cairn reaches across at that `share` of its height, m.
static func _cairn_round(wide: float, share: float) -> float:
	return wide * lerpf(0.84, 0.34, pow(share, 1.2))


## One ring of the stones a cairn is heaped of, `tall` m high.
static func _cairn_course(work: KitWork, round_it: float, share: float, tall: float) -> void:
	var stones: int = maxi(roundi(round_it * PI / 0.42), 3)
	for index: int in stones:
		var angle: float = TAU * (index + share * 3.7) / stones
		var out: Basis = Basis(Vector3.UP, angle + work.rng.randf_range(-0.2, 0.2))
		var deep: float = minf(0.5, round_it * 0.5)
		work.stone(
			out * Vector3(0.0, 0.0, round_it * 0.5 - deep * 0.42)
				+ Vector3.UP * (share * work.size.y + tall * 0.5),
			Vector3(0.46, tall * 1.06, deep), out * Basis(Vector3.RIGHT, 0.12)
		)


## Fallen stones over a patch of ground, none higher than `measure.y`: more
## of them and larger toward the middle, half of each in the ash.
static func strewn(work: KitWork, at: Vector3, measure: Vector3, thickness: float = 1.0) -> void:
	work.reach(at + Vector3(0.0, measure.y * 0.5, 0.0), measure)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	KitGround.bank(work, at, Vector3(measure.x, measure.y * 0.38, measure.z))
	for index: int in roundi(measure.x * measure.z / STONE_TO * 0.62 * thickness):
		var off: Vector2 = Vector2(
			by.rng.randfn(0.0, 0.24), by.rng.randfn(0.0, 0.24)
		).limit_length(0.44)
		var near: float = 1.0 - off.length() / 0.5
		var long: float = by.rng.randf_range(0.1, 0.2) + near * by.rng.randf_range(0.02, 0.26)
		var tall: float = minf(long * by.rng.randf_range(0.45, 0.8), measure.y * 0.8)
		var turn: Basis = Basis.from_euler(
			Vector3(
				by.rng.randf_range(-0.3, 0.3), by.rng.randf() * TAU, by.rng.randf_range(-0.3, 0.3)
			)
		)
		var stone: Vector3 = Vector3(long, tall, long * by.rng.randf_range(0.6, 0.95))
		var up: Vector3 = turn.inverse() * Vector3.UP
		var rise: float = up.abs().dot(stone) * 0.5
		var middle: float = minf(tall * 0.12 + measure.y * 0.36 * near, measure.y - rise - 0.01)
		work.stone(at + Vector3(off.x * measure.x, middle, off.y * measure.z), stone, turn)


## A heap high enough to be solid: a mound of dust and small stuff with the
## stones lying in it.
static func heap(work: KitWork, at: Vector3, measure: Vector3, thickness: float = 1.0) -> void:
	KitGround.mound(work, at, measure, KitWork.STONE)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	for index: int in roundi(measure.x * measure.z / STONE_TO * 0.8 * thickness):
		var angle: float = by.rng.randf() * TAU
		var out: float = sqrt(by.rng.randf()) * 1.06
		var long: float = by.rng.randf_range(0.16, 0.5) * lerpf(1.1, 0.75, out)
		var tall: float = long * by.rng.randf_range(0.45, 0.8)
		var turn: Basis = Basis.from_euler(
			Vector3(
				by.rng.randf_range(-0.6, 0.6), by.rng.randf() * TAU, by.rng.randf_range(-0.6, 0.6)
			)
		)
		var foot: Vector3 = Vector3(
			cos(angle) * out * measure.x * 0.5, 0.0, sin(angle) * out * measure.z * 0.5
		)
		foot.y = KitGround.mound_height(minf(out, 1.0)) * measure.y - tall * 0.05
		work.stone(at + foot, Vector3(long, tall, long * by.rng.randf_range(0.6, 0.95)), turn)
