class_name KitSnags
extends RefCounted
## Burnt trees that still stand, whole or broken off halfway.

## How wide a box holds a limb and all its twigs, for each metre of it.
const LIMB_REACH: float = 1.15
## How much higher than it set out for a limb and its twigs end, for each metre.
const BENT_UP: float = 0.25


## One limb of a tree: from where, which way, how long and how thick, m.
class Limb:
	var root: Vector3
	var way: Vector3
	var long: float
	var thick: float


const MODULES: Dictionary[StringName, Vector3] = {
	&"snag": Vector3(0.44, 9.0, 0.44), &"snag_split": Vector3(0.6, 7.5, 0.6),
}
## How thick a trunk still is, as a share, where it ends: whole, what is solid
## of a broken one, and what is drawn of that.
const TIP: float = 0.22
const TORN_AT: float = 0.6
const TORN_DRAWN: float = 0.5
## Where it tore, seen from outside in: how far out the ring of the trunk, the
## torn rim, the lip inside it and the rotten middle are, in radii; and how
## high the rim stands on its low and on its high side.
const TORN_OUT: PackedFloat32Array = [1.0, 0.9, 0.62, 0.04]
const TORN_HIGH: Vector2 = Vector2(0.3, 3.8)
const HOLLOW: float = 0.6
const SIDES: int = 7
## Up to which step of its trunk the lower part of a broken one goes, far off.
const FAR_JOINT: int = 3
## And from which step on that of a whole one is a single box, twigs and all.
const FAR_WHOLE: int = 4
const RAISED: Array[StringName] = []
## Only their trunks are solid, as of the trees that stand about by the
## thousand.
const BRANCHED: Array[StringName] = [&"snag", &"snag_split"]


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"snag": _snag(work, 1.0)
		&"snag_split": _snag(work, 0.62)


## A burnt tree: a trunk that never grew quite straight and the thick ends of
## its limbs. `whole`: how much of its height the trunk still has before it
## is torn off.
static func _snag(work: KitWork, whole: float) -> void:
	var high: float = work.size.y
	var thick: float = work.size.x * 0.5
	var lean: Vector3 = Vector3(
		work.rng.randf_range(-0.05, 0.05), 1.0, work.rng.randf_range(-0.05, 0.05)
	)
	var bend: float = work.rng.randf() * TAU
	var path: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var burns: PackedFloat32Array = PackedFloat32Array()
	var steps: int = 7
	for step: int in steps + 1:
		var share: float = float(step) / steps
		var y: float = share * high - (0.5 if step == 0 else 0.0)
		var sway: Vector3 = Vector3(
			cos(bend + share * 3.4), 0.0, sin(bend + share * 2.6)
		) * high * 0.028 * share * (1.0 + share)
		path.append(lean * y + sway)
		var radius: float = thick * lerpf(1.0, TIP if whole >= 1.0 else TORN_AT, pow(share, 0.85))
		radii.append(radius * (1.45 if step == 0 else 1.0))
		burns.append(lerpf(0.95, 0.6, share) * lerpf(0.6, 1.0, work.burn))
	for step: int in range(0, steps, 2):
		var from: Vector3 = path[step]
		var to: Vector3 = path[mini(step + 2, steps)]
		var way: Vector3 = (to - from).normalized()
		var wide: float = (
			radii[step] / (1.45 if step == 0 else 1.0) + radii[mini(step + 2, steps)]
		) * 0.92
		work.solid(
			(from + to) * 0.5, Vector3(wide, from.distance_to(to), wide), KitWork.WOOD,
			Basis(Quaternion(Vector3.UP, way))
		)
	var limbs: Array[Limb] = _limbs(work, path, thick, bend, 7 if whole >= 1.0 else 4)
	# It is no lower from far off: the last of the trunk goes on as far as the twigs.
	var torn: float = radii[steps] * (1.2 if whole >= 1.0 else 2.6)
	var top: Vector3 = path[steps] + Vector3.UP * torn
	for limb: Limb in limbs:
		var tip: Vector3 = limb.root + (limb.way + Vector3.UP * BENT_UP) * limb.long
		top = tip if tip.y > top.y else top
	if whole >= 1.0:
		work.plains.append_array(work.solids.slice(0, FAR_WHOLE / 2))
		work.plain(path[FAR_WHOLE], top, work.solids[FAR_WHOLE / 2].half.x * 2.0, KitWork.WOOD)
	else:
		# The thick torn end is seen from far off, as one with what is under it.
		for part: Vector2i in [Vector2i(0, FAR_JOINT), Vector2i(FAR_JOINT, steps)]:
			work.plain(path[part.x], path[part.y], radii[part.y] * 2.0, KitWork.WOOD)
		work.plain(path[steps - 1], top, radii[steps] * 1.4, KitWork.WOOD)
	for limb: Limb in limbs:
		work.reach(limb.root + limb.way * limb.long * 0.5, Vector3.ONE * limb.long * LIMB_REACH)
		if limb.long > 1.0:
			work.plain(
				limb.root, limb.root + limb.way * limb.long * 0.85, limb.thick * 1.4, KitWork.WOOD
			)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	by.tint = Color.WHITE * by.rng.randf_range(0.75, 1.0)
	if whole >= 1.0:
		path.append(path[steps] + Vector3(0.02, torn, 0.01))
		radii.append(0.01)
		burns.append(0.9)
	else:
		for step: int in steps + 1:
			radii[step] *= lerpf(1.0, TORN_DRAWN / TORN_AT, float(step) / steps)
	by.tube(path, radii, SIDES, burns)
	if whole < 1.0:
		_torn_end(by, path[steps], (path[steps] - path[steps - 1]).normalized(), radii[steps])
	roots(by, thick)
	for limb: Limb in limbs:
		limb_on(by, limb.root, limb.way, limb.long, limb.thick, 3 if limb.long > 1.0 else 1)


## The end of a trunk that the wind tore off, `out` thick: splinters that stand
## up on the side that held longest, and rot in the middle.
static func _torn_end(by: KitMesh, at: Vector3, way: Vector3, out: float) -> void:
	var right: Vector3 = way.cross(Vector3.BACK).normalized()
	var side: Vector3 = right.cross(way)
	var held: float = by.rng.randf() * TAU
	var highs: PackedFloat32Array = PackedFloat32Array()
	for corner: int in SIDES:
		var much: float = pow(0.5 + 0.5 * cos(TAU * corner / SIDES - held), 2.0)
		highs.append(lerpf(TORN_HIGH.x, TORN_HIGH.y, much * by.rng.randf_range(0.45, 1.0)) * out)
	var rows: Array[PackedVector3Array] = []
	for ring: int in TORN_OUT.size():
		var row: PackedVector3Array = PackedVector3Array()
		for corner: int in SIDES + 1:
			var angle: float = TAU * corner / SIDES
			var high: float = highs[corner % SIDES]
			var up: float = [-0.1 * out, high, high * 0.45, -HOLLOW * out][ring]
			row.append(
				at + (right * cos(angle) + side * sin(angle)) * TORN_OUT[ring] * out + way * up
			)
		rows.append(row)
	by.skin(rows, false, [0.7, 0.5, 0.85, 1.0], Vector2(by.rng.randf(), by.rng.randf()))


## Where limbs grow from the trunk `path`: round and round it, longer and
## flatter below, short and steep toward the top.
static func _limbs(
	work: KitWork, path: PackedVector3Array, thick: float, bend: float, count: int
) -> Array[Limb]:
	var made: Array[Limb] = []
	var steps: int = path.size() - 1
	for index: int in count:
		var limb: Limb = Limb.new()
		var share: float = lerpf(0.34, 0.93, (index + work.rng.randf_range(0.0, 0.7)) / count)
		var at: float = share * steps
		limb.root = path[floori(at)].lerp(path[floori(at) + 1], at - floorf(at))
		var angle: float = index * 2.4 + work.rng.randf_range(-0.5, 0.5) + bend
		var up: float = lerpf(0.35, 1.1, share) + work.rng.randf_range(-0.15, 0.2)
		limb.way = Vector3(cos(angle), up, sin(angle)).normalized()
		limb.long = work.size.y * lerpf(0.27, 0.13, share) * work.rng.randf_range(0.55, 1.15)
		limb.thick = thick * lerpf(0.36, 0.2, share)
		made.append(limb)
	return made


static func roots(by: KitMesh, thick: float) -> void:
	for root: int in 4:
		var angle: float = root * TAU / 4.0 + by.rng.randf_range(-0.4, 0.4)
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		by.tube(
			[
				out * thick * 0.5 + Vector3.UP * thick * 1.7,
				out * thick * 1.7 + Vector3.UP * thick * 0.35, out * thick * 3.2 - Vector3.UP * 0.08
			],
			[thick * 0.5, thick * 0.42, thick * 0.16], 5, [0.9, 0.8, 0.7]
		)


## A limb from `root`, crooked, broken short, with smaller ones on it.
static func limb_on(
	by: KitMesh, root: Vector3, way: Vector3, long: float, thick: float, twigs: int
) -> void:
	var path: PackedVector3Array = [root]
	var heading: Vector3 = way
	for step: int in 3:
		heading = (
			heading + Vector3(
				by.rng.randf_range(-0.32, 0.32), by.rng.randf_range(-0.12, 0.34),
				by.rng.randf_range(-0.32, 0.32)
			)
		).normalized()
		path.append(path[step] + heading * long / 3.0)
	by.tube(path, [thick, thick * 0.74, thick * 0.5, thick * 0.12], 4, [0.8, 0.85, 0.9, 1.0])
	for twig: int in twigs:
		var from: Vector3 = path[1 + twig % 2]
		var side: Vector3 = (
			heading + Vector3(
				by.rng.randf_range(-0.9, 0.9), by.rng.randf_range(-0.2, 0.7),
				by.rng.randf_range(-0.9, 0.9)
			)
		).normalized()
		var reach: float = long * by.rng.randf_range(0.25, 0.5)
		by.tube(
			[from, from + side * reach * 0.5 + Vector3.UP * reach * 0.06, from + side * reach],
			[thick * 0.5, thick * 0.34, thick * 0.08], 3, [0.9, 0.95, 1.0]
		)
