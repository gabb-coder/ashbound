class_name KitCarts
extends RefCounted
## What things were moved on: spoked wheels, hand carts, a farm cart, a
## barrow. Wheels are 0.55 to 0.7 m in radius, beds 0.75 m up.

const MODULES: Dictionary[StringName, Vector3] = {
	&"wheel": Vector3(1.1, 1.1, 0.24), &"wheel_down": Vector3(1.1, 0.16, 1.1),
	&"cart_small": Vector3(3.7, 1.1, 1.5), &"cart_small_broken": Vector3(3.7, 1.3, 1.5),
	&"cart_big": Vector3(5.0, 1.4, 1.9), &"barrow": Vector3(1.9, 0.75, 0.7),
}
const RAISED: Array[StringName] = []
const SPOKES: int = 12
## The rim's wood, greyer than the spokes': it stood out in every weather.
const FELLOE: Color = Color(0.53, 0.55, 0.57)
## No cart is solid higher up than this, m.
const HIGHEST: float = 1.15
## The middle of a wheel is so far out from the side of its cart, and every
## wheel has sunk in by so much, m.
const WHEEL_OUT_AT: float = 0.16
const SUNK: float = 0.02
## Where the bed of a broken cart counts as standing, for what it is solid as:
## this share of a wheel's radius up.
const BROKEN_STANDS: float = 0.62


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	match module:
		&"wheel":
			var lean: Basis = Basis(Vector3.RIGHT, -0.16)
			wheel(
				work, Transform3D(lean, lean * Vector3(0.0, work.size.x * 0.5 - 0.03, 0.0)),
				work.size.x * 0.5
			)
		&"wheel_down":
			wheel(
				work, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.06), Vector3(0.0, 0.09, 0.0)),
				work.size.x * 0.5
			)
		&"cart_small": _cart(work, Vector3(2.0, 0.3, 1.1), 0.55, -0.15, false)
		&"cart_small_broken": _cart(work, Vector3(2.0, 0.3, 1.1), 0.55, -0.2, true)
		# A dray for stone: a low bed with no more than a kerb to it.
		&"cart_big": _cart(work, Vector3(2.8, 0.14, 1.35), 0.7, -0.1, false)
		&"barrow": _barrow(work)


## A wheel in the plane of x and y of `frame`, its middle there: an iron tyre
## on the rim, spokes, a hub. One or two spokes are out.
static func wheel(work: KitWork, frame: Transform3D, out: float) -> void:
	for turn: float in [0.0, PI * 0.25]:
		work.solid(
			frame.origin, Vector3(out * 1.64, out * 1.64, 0.08), KitWork.WOOD,
			frame.basis * Basis(Vector3.BACK, turn)
		)
	work.reach(frame.origin, Vector3(out * 2.0, out * 2.0, 0.26), frame.basis)
	if not work.is_drawn:
		return
	var segments: int = 16
	for band: int in 2:
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER if band == 0 else work.fittings)
		by.tint = FELLOE if band == 0 else work.iron_tint() * 0.8
		by.burn = work.burn * (0.8 if band == 0 else 0.3)
		var outer: float = out - 0.012 if band == 0 else out
		var inner: float = out - 0.09 if band == 0 else out - 0.012
		var deep: float = 0.035 if band == 0 else 0.03
		# A row for each corner and not for each edge: the grain runs down the
		# rows, and so round the rim.
		var rows: Array[PackedVector3Array] = []
		for corner: int in segments + 1:
			var angle: float = -TAU * corner / segments
			var row: PackedVector3Array = PackedVector3Array()
			for edge: Vector2 in [
				Vector2(inner, deep), Vector2(inner, -deep), Vector2(outer, -deep),
				Vector2(outer, deep), Vector2(inner, deep)
			]:
				row.append(frame * Vector3(sin(angle) * edge.x, cos(angle) * edge.x, edge.y))
			rows.append(row)
		by.skin(rows, false, [], Vector2(by.rng.randf(), 0.0))
	for spoke: int in SPOKES:
		if work.rng.randf() < 0.07:
			continue
		var way: Vector3 = Vector3(sin(TAU * spoke / SPOKES), cos(TAU * spoke / SPOKES), 0.0)
		work.beam(
			frame * (way * 0.07), frame * (way * (out - 0.08)), 0.045, 0.035, frame.basis.z,
			Vector2(-1.0, -1.0), false
		)
	work.pole(
		frame * Vector3(0.0, 0.0, -0.13), frame * Vector3(0.0, 0.0, 0.13), 0.1, 0.085,
		Vector2(-1.0, -1.0), false, SceneryMaterials.TIMBER, 8
	)
	work.pole(
		frame * Vector3(0.0, 0.0, 0.1), frame * Vector3(0.0, 0.0, 0.125), 0.09, 0.09,
		Vector2(0.2, 0.2), false, work.fittings, 8
	)


## A two-wheeled cart: `bed` long, how high its sides, wide. It rests on its
## shafts, which point toward +x, tipped by `tip`; a broken one has lost its
## near wheel and lies over on the end of its axle, the other wheel still on it
## and on the ground. One box, low enough for an animal to get at whoever climbs
## onto it.
static func _cart(
	work: KitWork, bed: Vector3, wheel_out: float, tip: float, is_broken: bool
) -> void:
	var roll: float = 0.33 if is_broken else 0.0
	var half: Vector3 = bed * 0.5
	# As high as the wheels that are left hold it, sunk in a little.
	var axle: Vector3 = Vector3(
		-work.size.x * 0.5 + half.x + 0.12,
		wheel_out * cos(roll) - (half.z + WHEEL_OUT_AT) * sin(roll) - SUNK, 0.0
	)
	var frame: Transform3D = Transform3D(
		Basis(Vector3.RIGHT, roll) * Basis(Vector3.BACK, tip * (0.7 if is_broken else 1.0)), axle
	)
	var lift: float = 0.2
	work.solid(
		frame * Vector3(0.0, lift + 0.03, 0.0), Vector3(bed.x, 0.12, bed.z), KitWork.WOOD,
		frame.basis
	)
	work.reach(frame * Vector3(0.0, lift, 0.0), Vector3(bed.x, 0.3, bed.z + 0.4), frame.basis)
	var boards: int = maxi(roundi(bed.z / 0.22), 3)
	for board: int in boards:
		var z: float = ((board + 0.5) / boards - 0.5) * bed.z
		var short: float = 0.0 if work.rng.randf() > 0.2 else work.rng.randf_range(0.2, 0.9)
		work.beam(
			frame * Vector3(-half.x + short, lift + 0.05, z),
			frame * Vector3(half.x, lift + 0.05, z), bed.z / boards - 0.015, 0.035, frame.basis.z,
			Vector2(1.0 if short > 0.0 else work.burn, work.burn * 0.5), false
		)
	for side: float in [-1.0, 1.0]:
		var z: float = side * half.z
		work.beam(
			frame * Vector3(-half.x, lift - 0.02, z * 0.86),
			frame * Vector3(half.x, lift - 0.02, z * 0.86), 0.09, 0.1, frame.basis.z,
			Vector2(-1.0, -1.0), false
		)
		var rails: int = 2 if bed.y > 0.2 else 1
		for rail: int in rails:
			var y: float = lift + 0.12 + bed.y * (rail + 0.5) / rails
			work.beam(
				frame * Vector3(-half.x, y, z), frame * Vector3(half.x, y, z), bed.y / rails * 0.86,
				0.03, frame.basis.y, Vector2(work.burn, work.burn * 0.6)
			)
		for post: int in 3:
			var x: float = (post - 1) * half.x * 0.9
			work.beam(
				frame * Vector3(x, lift, z + side * 0.03),
				frame * Vector3(x, lift + bed.y + 0.14, z + side * 0.05), 0.055, 0.045,
				frame.basis.x
			)
		# Its end rests on the ground, however the bed is tipped.
		var shaft: Vector3 = frame * Vector3(half.x + work.size.x - bed.x - 0.25, 0.0, z * 0.62)
		shaft.y = 0.05
		work.beam(
			frame * Vector3(half.x - 0.3, lift - 0.04, z * 0.8), shaft, 0.065, 0.075,
			frame.basis.z, Vector2(work.burn * 0.4, work.burn)
		)
	work.beam(
		frame * Vector3(half.x, lift + 0.12, -half.z), frame * Vector3(half.x, lift + 0.12, half.z),
		bed.y * 0.7, 0.03, frame.basis.y, Vector2(-1.0, -1.0), false
	)
	work.beam(
		frame * Vector3(0.0, 0.0, -half.z - 0.24), frame * Vector3(0.0, 0.0, half.z + 0.24), 0.1,
		0.1, frame.basis.x, Vector2(-1.0, -1.0), false
	)
	work.beam(
		frame * Vector3(0.0, lift * 0.5, -half.z * 0.8),
		frame * Vector3(0.0, lift * 0.5, half.z * 0.8), 0.14, 0.14, frame.basis.x,
		Vector2(-1.0, -1.0), false
	)
	for side: float in [-1.0, 1.0]:
		if is_broken and side > 0.0:
			continue
		var hub: Transform3D = Transform3D(
			Basis(Vector3.RIGHT, roll) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI),
			axle + Basis(Vector3.RIGHT, roll) * Vector3(0.0, 0.0, side * (half.z + WHEEL_OUT_AT))
		)
		wheel(work, hub, wheel_out)
	work.solids.clear()
	var stands: float = wheel_out * (BROKEN_STANDS if is_broken else 1.0) - SUNK
	var top: float = minf(stands + lift + bed.y + 0.1, HIGHEST)
	work.solid(
		Vector3(axle.x, top * 0.5, 0.0), Vector3(bed.x, top, bed.z + 0.4), KitWork.WOOD
	)


static func _barrow(work: KitWork) -> void:
	var back: float = -work.size.x * 0.5
	wheel(work, Transform3D(Basis.IDENTITY, Vector3(-back - 0.2, 0.19, 0.0)), 0.2)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-back - 0.2, 0.2, side * 0.09), Vector3(back, 0.52, side * 0.3), 0.05, 0.06
		)
		work.beam(
			Vector3(back + 0.55, 0.42, side * 0.24), Vector3(back + 0.45, 0.0, side * 0.27), 0.05,
			0.05
		)
		work.beam(
			Vector3(back + 0.5, 0.56, side * 0.3), Vector3(-back - 0.42, 0.42, side * 0.24), 0.26,
			0.025, Vector3.UP
		)
	work.beam(
		Vector3(back + 0.5, 0.43, 0.0), Vector3(-back - 0.42, 0.29, 0.0), 0.5, 0.03, Vector3.BACK
	)
	work.beam(
		Vector3(-back - 0.44, 0.44, -0.26), Vector3(-back - 0.36, 0.44, 0.26), 0.3, 0.025,
		Vector3.UP
	)
	work.solid(
		Vector3(0.05, 0.46, 0.0), Vector3(work.size.x * 0.5, 0.3, 0.56), KitWork.WOOD,
		Basis(Vector3.BACK, -0.14)
	)
