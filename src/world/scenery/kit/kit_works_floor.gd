class_name KitWorksFloor
extends RefCounted
## The works yard's own floor, under a hand's breadth high and never solid:
## great flags, broken and heaved, its kerbs, the sledges' ways, and what the
## fire under it threw up.

const MODULES: Dictionary[StringName, Vector3] = {
	&"works_floor": Vector3(9.0, 0.12, 7.0), &"kerb_line": Vector3(10.0, 0.15, 0.3),
	&"vent_heave": Vector3(7.0, 0.18, 7.0), &"sleepers_sunk": Vector3(6.0, 0.09, 2.2),
}

## Flags of the works, m, and how thick what is seen of one is.
const FLAG: Vector2 = Vector2(1.5, 1.05)
const THICK: float = 0.034
const SUNK: float = 0.06
## A wisp of straw in a joint: how long and wide it is, m, for how much of a
## joint, m, there is one, and how high over the ground it lies: lower than most
## flags' tops, so that their edges cut it off and not its own.
const WISP_LONG: Vector2 = Vector2(0.24, 0.38)
const WISP_WIDE: Vector2 = Vector2(0.15, 0.23)
const WISP_EACH: float = 0.6
const WISP_UP: Vector2 = Vector2(0.011, 0.018)
const WISP_TURN: float = 0.45
## Height of what grows there, m, and the share of joints with something in
## them: where the flags lie close, and where they have parted.
const WEED: Vector2 = Vector2(0.07, 0.17)
const GROWN: Vector2 = Vector2(0.22, 0.75)
## Nothing grows in a floor lower than this, m: where players are put down, and
## where no other plant is and one would cost a draw of its own.
const LEAST_GROWN: float = 0.08
## A vent's own ground is left alone, m from its middle.
const VENT_BARE: float = 2.0


static func build(work: KitWork, module: StringName) -> void:
	work.reach(Vector3.UP * work.size.y * 0.5, work.size)
	if not work.is_drawn:
		return
	match module:
		&"works_floor": _floor(work)
		&"kerb_line": _kerbs(work)
		&"vent_heave": _vent(work)
		&"sleepers_sunk": _sleepers(work)


## The frame of something flat on the ground: x and y along it, z up.
static func flat(at: Vector3, tip: Vector2, yaw: float) -> Transform3D:
	var turn: Basis = Basis.from_euler(Vector3(tip.x, yaw, tip.y)) * Basis(Vector3.RIGHT, -PI * 0.5)
	return Transform3D(turn, at)


## Great flags in broken bond: close where the ground kept still, tipped and
## parted where it did not, gone toward the edge. No joint runs through.
static func _floor(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	by.ash = 0.55
	var size: Vector3 = work.size
	var z: float = -size.z * 0.5
	# One bad place in every floor.
	var heave: Vector2 = Vector2(
		by.rng.randf_range(-0.3, 0.3) * size.x, by.rng.randf_range(-0.3, 0.3) * size.z
	)
	while z < size.z * 0.5 - 0.4:
		var deep: float = FLAG.y * by.rng.randf_range(0.72, 1.2)
		var x: float = -size.x * 0.5 - by.rng.randf() * FLAG.x * 0.6
		while x < size.x * 0.5:
			var long: float = FLAG.x * by.rng.randf_range(0.55, 1.35)
			var at: Vector2 = Vector2(x + long * 0.5, z + deep * 0.5)
			x += long
			var out: float = (at / Vector2(size.x, size.z) * 2.0).length()
			if out > by.rng.randf_range(0.62, 1.12):
				continue
			var near: float = clampf(1.0 - at.distance_to(heave) / 2.4, 0.0, 1.0)
			var loose: float = clampf(out - 0.35, 0.0, 0.6) + near
			var tip: Vector2 = Vector2(
				by.rng.randf_range(-1.0, 1.0), by.rng.randf_range(-1.0, 1.0)
			) * (
				minf(0.008 + 0.05 * loose, size.y * 0.55)
			)
			var frame: Transform3D = flat(
				Vector3(at.x, by.rng.randf_range(-0.024, -0.008) + near * 0.03, at.y), tip,
				by.rng.randf_range(-0.07, 0.07) * loose
			)
			KitWorksStone.colour(work, by, 0.6)
			_flag(by, frame, Vector2(long, deep) * 0.5, loose)
			if size.y > LEAST_GROWN:
				var share: float = lerpf(GROWN.x, GROWN.y, minf(loose, 1.0))
				var level: Transform3D = flat(Vector3(at.x, 0.0, at.y), Vector2.ZERO, 0.0)
				_joint(work, level * Transform3D(Basis.IDENTITY, Vector3.UP * deep * 0.5), long, share)
				_joint(work, level * Transform3D(
					Basis(Vector3.BACK, PI * 0.5), Vector3.LEFT * long * 0.5), deep, share)
		z += deep


## What has settled in the joint along x of `frame`, `long` m of it: a few wisps
## of straw with bare ground between, and here and there a tuft that found soil.
static func _joint(work: KitWork, frame: Transform3D, long: float, share: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.PLANTS)
	by.ash = 0.0
	if by.rng.randf() > share:
		return
	by.tint = KitWorksGround.GROWTH[1] * by.rng.randf_range(0.65, 1.05)
	var half: float = long * by.rng.randf_range(0.2, 0.48)
	var along: float = by.rng.randf_range(-1.0, 1.0) * (long * 0.5 - half)
	for wisp: int in clampi(roundi(half * 2.0 / WISP_EACH), 1, 2):
		var room: float = maxf(long * 0.5 - WISP_LONG.y * 0.5, 0.0)
		var at: Vector3 = Vector3(
			clampf(along + by.rng.randf_range(-0.9, 0.9) * half, -room, room),
			by.rng.randf_range(-0.03, 0.03), by.rng.randf_range(WISP_UP.x, WISP_UP.y)
		)
		var turn: Basis = Basis(Vector3.BACK, by.rng.randf_range(-WISP_TURN, WISP_TURN))
		var right: Vector3 = turn.x * by.rng.randf_range(WISP_LONG.x, WISP_LONG.y) * 0.5
		var up: Vector3 = turn.y * by.rng.randf_range(WISP_WIDE.x, WISP_WIDE.y) * 0.5
		by.card(
			frame * (at - right + up), frame * (at + right + up), frame * (at + right - up),
			frame * (at - right - up), KitWorksGround.LITTER
		)
	for tuft: int in by.rng.randi_range(0, 3):
		by.tint = KitWorksGround.GROWTH[by.rng.randi() % KitWorksGround.GROWTH.size()]
		by.tint *= by.rng.randf_range(0.75, 1.1)
		var foot: float = along + by.rng.randf_range(-0.9, 0.9) * half
		var high: float = by.rng.randf_range(WEED.x, WEED.y)
		for side: float in [-1.0, 1.0] as Array[float]:
			var run: Vector3 = Vector3(high * 0.95, high * by.rng.randf_range(-0.4, 0.4), 0.0)
			var lean: Vector3 = Vector3(0.0, side * high * by.rng.randf_range(0.2, 0.7), high)
			var at: Vector3 = Vector3(foot, 0.0, 0.0)
			by.card(
				frame * (at - run + lean), frame * (at + run + lean), frame * (at + run),
				frame * (at - run), KitWorksGround.GRASS[by.rng.randi() % KitWorksGround.GRASS.size()]
			)


## One of them, whole or cracked across with one half sunk.
static func _flag(by: KitMesh, frame: Transform3D, half: Vector2, loose: float) -> void:
	var stray: float = 0.05 + loose * 0.05
	var corners: PackedVector2Array = [
		Vector2(-half.x, half.y), half, Vector2(half.x, -half.y), -half
	]
	for corner: int in 4:
		corners[corner] -= corners[corner].sign() * Vector2(by.rng.randf(), by.rng.randf()) * stray
	if by.rng.randf() > 0.2 + loose * 0.3:
		KitWorksStone.stone(by, frame, corners, THICK, false, KitWorksStone.JOINT, SUNK)
		return
	var above: Vector2 = corners[0].lerp(corners[1], by.rng.randf_range(0.25, 0.75))
	var below: Vector2 = corners[3].lerp(corners[2], by.rng.randf_range(0.25, 0.75))
	KitWorksStone.stone(
		by, frame, [corners[0], above, below, corners[3]], THICK, false, 0.012, SUNK
	)
	if by.rng.randf() < 0.75:
		var lower: Transform3D = frame.translated(Vector3.DOWN * by.rng.randf_range(0.008, 0.03))
		KitWorksStone.stone(
			by, lower, [above, corners[1], corners[2], below], THICK, false, 0.012, SUNK
		)


## Kerbstones in a line that has settled; some are gone, one lies beside it.
static func _kerbs(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	by.ash = 0.5
	var ends: PackedFloat32Array = KitWorksStone.cuts(
		by.rng, -work.size.x * 0.5, work.size.x * 0.5, 1.05
	)
	for index: int in ends.size() - 1:
		KitWorksStone.colour(work, by, 0.62)
		var fate: float = by.rng.randf()
		if fate < 0.16:
			continue
		var is_out: bool = fate < 0.26
		var long: float = ends[index + 1] - ends[index] - 0.03
		by.box(
			Vector3(
				(ends[index] + ends[index + 1]) * 0.5, by.rng.randf_range(-0.02, 0.0) - (
					0.03 if is_out else 0.0
				),
				by.rng.randf_range(-0.02, 0.02) + (0.3 if is_out else 0.0)
			), Vector3(long, work.size.y * 1.8, work.size.z * by.rng.randf_range(0.9, 1.0)),
			Basis.from_euler(Vector3(
				by.rng.randf_range(-0.05, 0.05), by.rng.randf_range(-0.02, 0.02) + (
					0.5 if is_out else 0.0
				),
				by.rng.randf_range(-0.012, 0.012)
			)), KitMesh.Cut.WORN
		)


## The floor burst from below: slabs flung about and tipped away from the
## vent, and clinker, all on one side more than on the other. No ring.
static func _vent(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var reach: float = minf(work.size.x, work.size.z) * 0.5
	var toward: float = by.rng.randf() * TAU
	for index: int in 9:
		var angle: float = toward + by.rng.randfn(0.0, 0.9)
		var off: float = by.rng.randf_range(VENT_BARE + 0.55, reach - 0.5)
		var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
		var half: Vector2 = Vector2(by.rng.randf_range(0.25, 0.6), by.rng.randf_range(0.2, 0.42))
		var frame: Transform3D = flat(
			way * off + Vector3.UP * 0.02,
			Vector2(
				by.rng.randf_range(-0.12, 0.12), by.rng.randf_range(-0.12, 0.12)
			), by.rng.randf() * TAU
		)
		by.ash = 0.35
		KitWorksStone.colour(work, by, 0.5, clampf(1.3 - off / reach, 0.0, 0.9))
		_flag(by, frame, half, 0.7)
	# Clinker: lumps that lie as they fell, a few large and many small.
	by.ash = 0.7
	for index: int in 26:
		var angle: float = toward + by.rng.randfn(0.0, 1.3)
		var off: float = lerpf(VENT_BARE + 0.1, reach - 0.1, pow(by.rng.randf(), 1.6))
		var wide: float = lerpf(0.05, 0.2, pow(by.rng.randf(), 2.0))
		by.tint = Color.WHITE * by.rng.randf_range(0.34, 0.7)
		by.burn = by.rng.randf_range(0.2, 0.6)
		by.heap(
			Vector3(sin(angle) * off, wide * 0.16, cos(angle) * off),
			Vector3(wide * by.rng.randf_range(1.0, 1.6), wide * 0.6, wide),
			Basis.from_euler(Vector3(
				by.rng.randf_range(-0.3, 0.3), by.rng.randf() * TAU, by.rng.randf_range(-0.3, 0.3)
			)), by.rng.randf_range(0.35, 0.7)
		)


## Baulks the sledges ran on, let into the ground and worn down to it.
static func _sleepers(work: KitWork) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.ash = 0.7
	var count: int = roundi(work.size.x / 0.95)
	for index: int in count:
		if by.rng.randf() < 0.14:
			continue
		by.tint = Color.WHITE * by.rng.randf_range(0.5, 0.85)
		var long: float = work.size.z * by.rng.randf_range(
			0.6 if by.rng.randf() < 0.2 else 0.88, 1.0
		)
		by.box(
			Vector3(
				((index + 0.5) / count - 0.5) * work.size.x, by.rng.randf_range(-0.045, -0.015),
				by.rng.randf_range(-0.08, 0.08)
			),
			Vector3(0.24, 0.16, long),
			Basis.from_euler(
				Vector3(by.rng.randf_range(-0.012, 0.012), by.rng.randf_range(-0.07, 0.07), 0.0)
			),
			KitMesh.Cut.WORN, true, KitPhoto.board(by.rng, 0.24, long)
		)
