class_name KitFieldsHay
extends RefCounted
## Hay and corn as they were left in the fields: raked into cocks, strewn in
## the swath or off a load, bound in sheaves and set up to dry
## (KitFieldsThings lists them).

## Hay that has lain out for seven weeks under ash, drawn with the wood's
## photo.
const HAY: Color = Color(0.86, 0.74, 0.55)
## The solid steps of a haycock: how far out (0 to 1) each reaches.
const HAY_STEPS: PackedFloat32Array = [0.9, 0.72, 0.42]
## How high it is once it is drawn, as a share of its size.
const FAR_HIGH: float = 0.96
const HAY_SIDES: int = 14
const HAY_RINGS: int = 6
## Strewn hay: how many blades to a square metre, the most of them, how long
## and how wide one is, m, and how far off the swath's own way it may lie,
## degrees.
const BLADES: float = 34.0
const MOST_BLADES: int = 110
const BLADE_LONG: Vector2 = Vector2(0.3, 0.62)
const BLADE_WIDE: Vector2 = Vector2(0.01, 0.022)
const BLADE_OFF: float = 50.0
## The sheaves of a stook, two and two against each other, how thick one is
## where it is bound, m, and how high up that is.
const SHEAVES: int = 6
const SHEAF_THICK: float = 0.13
const BOUND_AT: float = 0.62
## The ears of all six lean in on each other and are as thick together as the
## stook is long: from afar it is one ridge, like a small tent, and not three
## people in a row.
const EARS_IN: float = 0.62


## How high hay lies, `out` of the way (0 to 1) from its middle to its rim:
## round on top and steep at its foot, as it was forked up.
static func hay_height(out: float) -> float:
	return maxf(1.0 - pow(out, 2.3), 0.0)


## Hay raked together to dry and never brought in.
static func haycock(work: KitWork) -> void:
	for out: float in HAY_STEPS:
		var top: float = hay_height(out) * work.size.y
		var wide: float = out * sqrt(0.5)
		work.solid(
			Vector3.UP * (top - 0.3) * 0.5,
			Vector3(work.size.x * wide, top + 0.3, work.size.z * wide), KitWork.DIRT
		)
	# From afar it is one heap.
	var far: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis.IDENTITY, Vector3.UP * work.size.y * 0.5 * FAR_HIGH),
		work.size * Vector3(0.5, 0.5 * FAR_HIGH, 0.5), KitWork.DIRT
	)
	far.narrows = 0.6
	work.plains.append(far)
	_hay(work, 36)


static func _hay(work: KitWork, stalks: int) -> void:
	var measure: Vector3 = work.size
	work.reach(Vector3.UP * measure.y * 0.5, measure * Vector3(1.24, 1.0, 1.24))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = HAY
	by.burn = work.burn * 0.3
	by.ash = 0.35
	var rows: Array[PackedVector3Array] = []
	var stray: PackedFloat32Array = PackedFloat32Array()
	for side: int in HAY_SIDES:
		stray.append(by.rng.randf_range(0.86, 1.06))
	for ring: int in HAY_RINGS + 1:
		var row: PackedVector3Array = PackedVector3Array()
		var out: float = maxf(float(ring) / HAY_RINGS, 0.02)
		for side: int in HAY_SIDES + 1:
			var angle: float = TAU * side / HAY_SIDES
			var lump: float = stray[(side + ring * 5) % HAY_SIDES] if ring > 0 else 1.0
			var wide: float = out * 0.5 * lerpf(1.0, stray[side % HAY_SIDES], out)
			var high: float = hay_height(out) * lump * measure.y * 0.96
			row.append(
				Vector3(
					sin(angle) * wide * measure.x, high if ring < HAY_RINGS else -0.25,
					cos(angle) * wide * measure.z
				)
			)
		rows.append(row)
	_combed(by, rows)
	by.round_off(Vector3.DOWN * measure.y * 0.3, measure, 0.6)
	for stalk: int in stalks:
		_wisp(by, measure)


## The skin of a cock in strips from the top down, each with its own piece of
## the photo: its stalks run downhill, as rain combs them, and not round and
## round like a sawn log.
static func _combed(by: KitMesh, rings: Array[PackedVector3Array]) -> void:
	for side: int in HAY_SIDES:
		var strip: Array[PackedVector3Array] = []
		for ring: PackedVector3Array in rings:
			strip.append(PackedVector3Array([ring[side], ring[side + 1]]))
		by.tint = HAY * by.rng.randf_range(0.8, 1.1)
		var first: int = by.corner_count()
		by.skin(strip, false, [], Vector2(by.rng.randf(), by.rng.randf()) * 3.0)
		by.finer(first, KitRicks.STALKS)


## Hay that lies as it fell: single blades, thick in the middle and thin
## toward the edge, with the ground showing through.
static func hay_spread(work: KitWork) -> void:
	var measure: Vector3 = work.size
	work.reach(Vector3.UP * measure.y * 0.5, measure * Vector3(1.24, 1.0, 1.24))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.ash = 0.15
	for blade: int in mini(roundi(measure.x * measure.z * BLADES), MOST_BLADES):
		var angle: float = by.rng.randf() * TAU
		var out: float = pow(by.rng.randf(), 0.7)
		var at: Vector3 = Vector3(sin(angle) * measure.x, 0.0, cos(angle) * measure.z) * out * 0.46
		at.y = 0.015 + (1.0 - out) * measure.y * by.rng.randf_range(0.2, 0.7)
		var turn: float = deg_to_rad(by.rng.randf_range(-BLADE_OFF, BLADE_OFF))
		var way: Vector3 = Vector3(cos(turn), by.rng.randf_range(-0.12, 0.12), sin(turn)).normalized()
		way *= by.rng.randf_range(BLADE_LONG.x, BLADE_LONG.y) * 0.5
		var side: Vector3 = Vector3(-way.z, 0.0, way.x).normalized()
		side *= by.rng.randf_range(BLADE_WIDE.x, BLADE_WIDE.y) * 0.5
		by.tint = HAY * by.rng.randf_range(0.55, 1.1)
		by.burn = work.burn * by.rng.randf_range(0.0, 0.6)
		# Its length is the photo's height: the grain runs along it.
		by.quad(
			at - way + side, at - way - side, at + way - side * 0.4, at + way + side * 0.4,
			Vector2(by.rng.randf(), by.rng.randf()) * 3.0
		)
	by.round_off(Vector3.DOWN * 30.0, Vector3.ONE, 0.8)


## A few stalks that stick out of it, lying the way they slid.
static func _wisp(by: KitMesh, measure: Vector3) -> void:
	var angle: float = by.rng.randf() * TAU
	var out: float = sqrt(by.rng.randf_range(0.02, 0.96))
	var foot: Vector3 = Vector3(sin(angle) * measure.x, 0.0, cos(angle) * measure.z) * out * 0.47
	foot.y = hay_height(out) * measure.y * 0.93
	var down: Vector3 = Vector3(sin(angle), -measure.y * 1.6 * out, cos(angle)).normalized()
	var side: Vector3 = Vector3(cos(angle), 0.0, -sin(angle)) * by.rng.randf_range(-1.4, 1.4)
	var way: Vector3 = (down + side).normalized() * by.rng.randf_range(0.2, 0.5)
	by.tint = HAY * by.rng.randf_range(0.6, 1.15)
	var lift: Vector3 = Vector3.UP * measure.y * 0.05
	by.tube(
		[foot - way * 0.5, foot + lift, foot + way * 0.5 + lift * 0.6], [0.012, 0.014, 0.004], 3
	)


## Sheaves set up two and two, their ears together, to dry; now and then one
## has slid down.
static func stook(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(
		Vector3.UP * size.y * 0.2, Vector3(size.x * 0.86, size.y * 0.6, size.z * 0.66), KitWork.DIRT
	)
	work.solid(
		Vector3.UP * size.y * 0.5, Vector3(size.x * 0.68, size.y * 0.8, size.z * 0.3), KitWork.DIRT
	)
	work.reach(Vector3.UP * size.y * 0.5, size * Vector3(1.24, 1.1, 1.3))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.ash = 0.2
	var slid: int = by.rng.randi() % (SHEAVES * 2)
	for sheaf: int in SHEAVES:
		var side: float = 1.0 if sheaf % 2 == 0 else -1.0
		var x: float = (float(sheaf / 2) - 1.0) * size.x * 0.31 + by.rng.randf_range(-0.04, 0.04)
		var foot: Vector3 = Vector3(x * 1.08, -0.08, side * size.z * 0.4)
		var tip: Vector3 = Vector3(
			x * EARS_IN, size.y * by.rng.randf_range(0.93, 1.0), -side * size.z * 0.07
		)
		if sheaf == slid:
			tip = Vector3(x + side * 0.12, size.y * 0.7, side * size.z * 0.12)
		_sheaf(by, foot, tip)


## A bundle of straw bound once: wide at its foot, open again at the ears.
static func _sheaf(by: KitMesh, foot: Vector3, tip: Vector3) -> void:
	by.tint = HAY * by.rng.randf_range(0.78, 1.12)
	by.burn = by.rng.randf_range(0.0, 0.25)
	var first: int = by.corner_count()
	by.tube(
		[foot, foot.lerp(tip, BOUND_AT), foot.lerp(tip, 0.86), tip],
		[SHEAF_THICK * 1.6, SHEAF_THICK * 1.25, SHEAF_THICK * 1.65, SHEAF_THICK * 1.2], 5
	)
	by.finer(first, KitRicks.STALKS)
	var way: Vector3 = (tip - foot).normalized()
	for ear: int in 2:
		var out: Vector3 = Vector3(by.rng.randf_range(-1.0, 1.0), 0.25, by.rng.randf_range(-1.0, 1.0))
		var from: Vector3 = foot.lerp(tip, 0.84) + out * SHEAF_THICK * 0.8
		by.tint = HAY * by.rng.randf_range(0.7, 1.2)
		by.tube([from, from + (way + out * 0.55).normalized() * 0.24], [0.016, 0.004], 3)
