class_name KitRicks
extends RefCounted
## Frames that corn ricks were built on, over staddle stones, the bed of ash
## where one burnt, and a whole rick of hay (listed with KitFieldsThings).

const MODULES: Dictionary[StringName, Vector3] = {
	&"rick_frame": Vector3(3.0, 0.24, 3.0), &"rick_burnt": Vector3(3.6, 0.28, 3.4),
}
const RAISED: Array[StringName] = [&"rick_frame"]
## A rick from its foot to its ridge: how far out its side is, as a share of
## half its width, and how high, as a share of the whole. It leans out to the
## eaves, so that the rain drips clear of its foot.
const SIDE: PackedVector2Array = [
	Vector2(0.78, -0.05), Vector2(0.82, 0.15), Vector2(0.9, 0.36), Vector2(0.92, 0.6),
]
const THATCH: PackedVector2Array = [
	Vector2(1.08, 0.55), Vector2(1.0, 0.62), Vector2(0.78, 0.74), Vector2(0.5, 0.87), Vector2(0.2, 0.97), Vector2(0.0, 1.0),
]
## How far in from the end the ridge begins, m: the ends are hipped.
const HIP: float = 1.1
const LENGTHS: int = 7
## Its sides are solid up to here, of the whole: higher than anybody jumps.
const WALL: float = 0.62
const WISPS: int = 96
## The photo of boards, so much narrower, is hay that hangs or thatch that is
## combed down. Not shorter as well: the ends of the boards would lie in rows
## like bricks.
const STALKS: Vector2 = Vector2(6.0, 0.7)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"rick_frame": _rick_frame(work)
		&"rick_burnt": _rick_burnt(work)


## Two bearers and the bars across them, charred through in places. Lies on
## staddles.
static func _rick_frame(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for side: float in [-0.66, 0.66]:
		work.beam(
			Vector3(-half.x, 0.08, side * half.z), Vector3(half.x, 0.08, side * half.z), 0.16, 0.16,
			Vector3.BACK, Vector2(work.burn * 0.6, minf(work.burn * 1.3, 1.0))
		)
	# Too close together to fall through: one box.
	work.solid(Vector3(0.0, 0.21, 0.0), Vector3(work.size.x * 0.96, 0.1, work.size.z), KitWork.WOOD)
	for bar: int in 6:
		if work.rng.randf() < 0.18:
			continue
		var x: float = (bar / 5.0 - 0.5) * work.size.x * 0.94
		var left: float = 1.0 if work.rng.randf() > 0.3 else work.rng.randf_range(-0.2, 0.5)
		work.beam(
			Vector3(x, 0.21, -half.z),
			Vector3(x + work.rng.randf_range(-0.05, 0.05), 0.21, half.z * left), 0.1, 0.1,
			Vector3.RIGHT, Vector2(work.burn, 1.0 if left < 1.0 else work.burn), false
		)


## Where the rick itself burnt: a pale ring of ash, black in its middle, a
## few bars sunk into it.
static func _rick_burnt(work: KitWork) -> void:
	KitGround.bank(work, Vector3.ZERO, Vector3(work.size.x, 0.2, work.size.z))
	for index: int in 7:
		var angle: float = work.rng.randf() * TAU
		var way: Vector3 = Vector3(cos(angle), 0.03, sin(angle)) * work.rng.randf_range(0.35, 0.8)
		var at: Vector3 = Vector3(
			work.rng.randf_range(-0.7, 0.7), 0.12, work.rng.randf_range(-0.7, 0.7)
		)
		work.beam(at - way, at + way, 0.09, 0.09, Vector3.UP, Vector2(1.0, 1.0), false)


## A rick of the summer's hay: long, bellied out to its eaves, hipped at both
## ends, thatched with straw and roped down. From one end the hay for the
## winter was to be cut; nobody got further than the first step.
static func rick(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(
		Vector3.UP * size.y * (WALL - 0.05) * 0.5,
		Vector3(size.x * 0.96, size.y * (WALL + 0.05), size.z * 0.95), KitWork.DIRT
	)
	work.solid(
		Vector3.UP * size.y * 0.72,
		Vector3(size.x - HIP * 0.7, size.y * 0.22, size.z * 0.68), KitWork.DIRT
	)
	work.solid(
		Vector3.UP * size.y * 0.87, Vector3(size.x - HIP * 2.0, size.y * 0.2, size.z * 0.28),
		KitWork.DIRT
	)
	work.reach(Vector3.UP * size.y * 0.5, size * Vector3(1.1, 1.06, 1.12))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.ash = 0.25
	by.burn = work.burn * 0.3
	_rick_part(by, size, SIDE, 0.0, KitFieldsHay.HAY * 1.1)
	by.ash = 0.5
	_rick_part(by, size, THATCH, HIP, KitFieldsHay.HAY * 0.72)
	by.finer(0, STALKS)
	by.round_off(Vector3.UP * size.y * 0.3, size, 0.35)
	for wisp: int in WISPS:
		_rick_wisp(by, size)
	_rick_ropes(by, size)


## All the way round at the heights of `profile`; at its last one it has drawn
## in by `hip` at the ends. In strips, each with its own piece of the photo.
static func _rick_part(
	by: KitMesh, size: Vector3, profile: PackedVector2Array, hip: float, tint: Color
) -> void:
	var round_it: PackedVector2Array = PackedVector2Array()
	for side: int in [1, -1]:
		for step: int in LENGTHS + 1:
			round_it.append(Vector2(side * (float(step) / LENGTHS * 2.0 - 1.0), side))
	var lumps: PackedFloat32Array = PackedFloat32Array()
	for index: int in round_it.size() * profile.size():
		lumps.append(by.rng.randf_range(-0.1, 0.1))
	for index: int in round_it.size():
		var strip: Array[PackedVector3Array] = []
		for level: int in range(profile.size() - 1, -1, -1):
			var row: PackedVector3Array = PackedVector3Array()
			var up: float = 1.0 - profile[level].x
			for corner: int in 2:
				var which: int = (index + corner) % round_it.size()
				var at: Vector2 = round_it[which]
				var lump: float = lumps[which * profile.size() + level]
				row.append(Vector3(
					at.x * (size.x * 0.5 - (up * hip if hip > 0.0 else up * 0.6) + lump),
					profile[level].y * size.y + (lump * 0.6 if level > 0 else 0.0),
					at.y * (profile[level].x * size.z * 0.5 + lump * minf(profile[level].x * 4.0, 1.0))
				))
			strip.append(row)
		by.tint = tint * by.rng.randf_range(0.84, 1.12)
		by.skin(strip, false, [], Vector2(by.rng.randf(), by.rng.randf()) * 3.0)


## Hay that hangs out of its sides, most of it from under the eaves.
static func _rick_wisp(by: KitMesh, size: Vector3) -> void:
	var side: float = 1.0 if by.rng.randf() < 0.5 else -1.0
	var at: Vector3 = Vector3(by.rng.randf_range(-0.46, 0.46) * size.x, 0.0, side * size.z * 0.5)
	var out: Vector3 = Vector3.BACK * side
	if by.rng.randf() < 0.3:
		at = Vector3(side * size.x * 0.49, 0.0, by.rng.randf_range(-0.4, 0.4) * size.z)
		out = Vector3.RIGHT * side
	at.y = size.y * (0.57 if by.rng.randf() < 0.7 else by.rng.randf_range(0.2, 0.55))
	var way: Vector3 = (out + Vector3(
		by.rng.randf_range(-0.8, 0.8), by.rng.randf_range(-1.6, -0.5), by.rng.randf_range(-0.3, 0.3)
	)).normalized() * by.rng.randf_range(0.2, 0.36)
	by.tint = KitFieldsHay.HAY * by.rng.randf_range(0.55, 1.1)
	by.tube([at - out * 0.12, at + way], [0.03, 0.005], 3)


## Two ropes over the thatch with a stone at either end of them.
static func _rick_ropes(by: KitMesh, size: Vector3) -> void:
	for x: float in [-0.22, 0.2]:
		var along: float = x * size.x
		by.tint = Color(0.5, 0.44, 0.36)
		var path: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		for side: float in [-1.0, 1.0]:
			var half: PackedVector3Array = PackedVector3Array(
				[Vector3(along, size.y * 0.42, side * size.z * 0.535)]
			)
			for point: Vector2 in THATCH:
				half.append(
					Vector3(along, point.y * size.y + 0.08, side * (point.x * size.z * 0.5 + 0.05))
				)
			if side > 0.0:
				half.reverse()
				half.remove_at(0)
			path.append_array(half)
			by.tint = Color(0.5, 0.48, 0.45)
			by.box(
				Vector3(along, size.y * 0.42 - 0.1, side * size.z * 0.535), Vector3(0.26, 0.22, 0.2),
				Basis(Vector3.UP, by.rng.randf()), KitMesh.Cut.HEWN, true
			)
		for point: Vector3 in path:
			radii.append(0.018)
		by.tint = Color(0.5, 0.44, 0.36)
		by.tube(path, radii, 3)
