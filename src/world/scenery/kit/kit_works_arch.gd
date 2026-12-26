class_name KitWorksArch
extends RefCounted
## The works yard's arch: the stone the level's solid cores are faced with,
## within a hand's breadth of them, and what is left over its lintel.

const MODULES: Dictionary[StringName, Vector3] = {
	&"arch_lintel": Vector3(12.0, 2.0, 2.4), &"arch_pad": Vector3(4.0, 0.5, 4.6),
	&"parapet_ruin": Vector3(8.0, 1.2, 2.4),
}
const RAISED: Array[StringName] = [
	&"arch_lintel", &"arch_pad", &"parapet_ruin",
]

## How much of a lintel bears on its piers at either end, as a share.
const BEARING: float = 0.23
## The wedges between them, an odd number, and how far the outermost lean.
const WEDGES: int = 9
const FAN: float = 0.42
const COURSE: Vector2 = Vector2(0.86, 1.1)
const LONG: float = 1.9
const PROUD: Vector2 = Vector2(0.015, 0.075)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"arch_lintel": _lintel(work)
		&"arch_pad": _pad(work)
		&"parapet_ruin": _parapet(work)


## Wedge stones that hold one another up across the opening, blocks in courses
## where they bear on the piers.
static func _lintel(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.22)
	work.plains.append(ScenerySolid.make(
		Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5), size * 0.5, KitWork.STONE
	))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var half: float = size.x * 0.5
	var clear: float = size.x * (0.5 - BEARING)
	for index: int in [0, 2]:
		var face: Transform3D = KitWorksTowers.side(size, index)
		for number: int in WEDGES:
			# The key stands a little lower and prouder than the rest.
			var is_key: bool = number == WEDGES / 2
			var from: Vector2 = _joint(number, clear, size.y)
			var to: Vector2 = _joint(number + 1, clear, size.y)
			KitWorksStone.colour(work, by, 0.66, work.soot(0.35))
			KitWorksStone.stone(
				by, face, [
					Vector2(from.y, size.y), Vector2(to.y, size.y), Vector2(to.x, 0.0),
					Vector2(from.x, 0.0)
				],
				0.088 if is_key else by.rng.randf_range(PROUD.x, PROUD.y), number % 3 == 1
			)
		for side: float in [-1.0, 1.0]:
			_coursed(
				work, by, face, Rect2(clear if side > 0.0 else -half, 0.0, half - clear, size.y),
				_joint(0, clear, size.y).y + clear
			)
	for index: int in [1, 3]:
		_coursed(
			work, by, KitWorksTowers.side(size, index), Rect2(-size.z * 0.5, 0.0, size.z, size.y),
			0.0
		)
	_soffit(work, by, clear)
	_cracks(work, by, clear)


## Where joint `number` of the wedges meets the lintel's lower edge (x) and its
## upper one (y).
static func _joint(number: int, clear: float, high: float) -> Vector2:
	var share: float = float(number) / WEDGES * 2.0 - 1.0
	return Vector2(share * clear, share * (clear + FAN * high))


## Blocks in courses over `area` of a face. `slant`: the edge toward the middle
## follows the last wedge, which leans over it by so much at the top.
static func _coursed(
	work: KitWork, by: KitMesh, face: Transform3D, area: Rect2, slant: float
) -> void:
	var y: float = area.position.y
	var rows: int = maxi(roundi(area.size.y / COURSE.y), 1)
	var is_left: bool = area.position.x < 0.0
	for row: int in rows:
		var top: float = y + area.size.y / rows
		var low: float = slant * (y - area.position.y) / area.size.y
		var high: float = slant * (top - area.position.y) / area.size.y
		var ends: PackedFloat32Array = KitWorksStone.cuts(
			by.rng, area.position.x, area.end.x, LONG * by.rng.randf_range(0.8, 1.2)
		)
		for index: int in ends.size() - 1:
			var from: Vector2 = Vector2(ends[index], ends[index])
			var to: Vector2 = Vector2(ends[index + 1], ends[index + 1])
			if is_left and index == ends.size() - 2:
				to += Vector2(low, high)
			elif not is_left and index == 0 and slant != 0.0:
				from -= Vector2(low, high)
			KitWorksStone.colour(work, by, 0.62, work.soot(0.5))
			KitWorksStone.stone(
				by, face, [
					Vector2(from.y, top), Vector2(to.y, top), Vector2(to.x, y), Vector2(from.x, y)
				],
				by.rng.randf_range(PROUD.x, PROUD.y), by.rng.randf() < 0.35
			)
		y = top


## Its underside, which whoever walks through looks up at.
static func _soffit(work: KitWork, by: KitMesh, clear: float) -> void:
	var under: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	by.ash = 0.0
	for number: int in WEDGES:
		var from: float = _joint(number, clear, work.size.y).x
		var to: float = _joint(number + 1, clear, work.size.y).x
		var split: float = by.rng.randf_range(-0.2, 0.2) * work.size.z
		for part: Vector2 in [
			Vector2(-work.size.z * 0.5, split), Vector2(split, work.size.z * 0.5)
		]:
			KitWorksStone.colour(work, by, 0.5, work.soot(0.9))
			KitWorksStone.square(
				by, under, Vector2(from, part.x), Vector2(to, part.y),
				by.rng.randf_range(0.01, 0.06) + (0.03 if number == WEDGES / 2 else 0.0)
			)
	by.ash = work.ash


## Settled long ago: two cracks run up through the wedges from under a joint.
static func _cracks(work: KitWork, by: KitMesh, clear: float) -> void:
	by.tint = Color(0.05, 0.05, 0.05)
	by.burn = 0.0
	for index: int in [0, 2]:
		var face: Transform3D = KitWorksTowers.side(work.size, index)
		for start: float in [-0.52, 0.3]:
			var at: Vector2 = Vector2(start * clear, 0.0)
			while at.y < work.size.y * 0.86:
				var next: Vector2 = at + Vector2(
					by.rng.randf_range(-0.16, 0.2), by.rng.randf_range(0.2, 0.42)
				)
				var wide: float = 0.03 * (1.0 - at.y / work.size.y) + 0.006
				by.quad(
					face * Vector3(next.x - wide, next.y, 0.099), face * Vector3(
						next.x + wide, next.y, 0.098
					),
					face * Vector3(at.x + wide * 1.2, at.y, 0.099), face * Vector3(
						at.x - wide * 1.2, at.y, 0.098
					)
				)
				at = next


## The spread stones a lintel beds on, a course that stands out on every side.
static func _pad(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.22, 0.04, 0.22))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	for index: int in 4:
		var face: Transform3D = KitWorksTowers.side(size, index)
		var half: float = (size.x if index % 2 == 0 else size.z) * 0.5 + 0.08
		var split: float = by.rng.randf_range(-0.3, 0.3)
		for part: Vector2 in [Vector2(-half, split), Vector2(split, half)]:
			KitWorksStone.colour(work, by, 0.7, work.soot(0.5))
			KitWorksStone.square(by, face, Vector2(part.x, 0.0), Vector2(part.y, size.y), 0.1)


## A row of blocks over a lintel, most of them fallen: solid, for a round
## would meet them.
static func _parapet(work: KitWork) -> void:
	work.reach(Vector3.UP * work.size.y * 0.5, work.size + Vector3.ONE * 0.2)
	for side: float in [-1.0, 1.0]:
		var ends: PackedFloat32Array = KitWorksStone.cuts(
			work.rng, -work.size.x * 0.5, work.size.x * 0.5, LONG
		)
		for index: int in ends.size() - 1:
			var share: float = absf(ends[index]) / work.size.x * 2.0
			if work.rng.randf() > lerpf(0.25, 0.95, share):
				continue
			var tall: float = work.size.y * work.rng.randf_range(0.55, 1.0) * lerpf(0.6, 1.0, share)
			KitWorksTowers.put_block(
				work, Vector3(
					(ends[index] + ends[index + 1]) * 0.5, tall * 0.5 - 0.05,
					side * (work.size.z * 0.5 - 0.5)
				),
				Vector3(ends[index + 1] - ends[index] - 0.04, tall, 0.9),
				Basis(Vector3.UP, work.rng.randf_range(-0.05, 0.05))
			)
