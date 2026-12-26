class_name KitBarrels
extends RefCounted
## Barrels and butts, whole, lying, and burnt until their hoops let go; a
## bucket.

const MODULES: Dictionary[StringName, Vector3] = {
	&"barrel": Vector3(0.62, 0.86, 0.62), &"barrel_down": Vector3(0.86, 0.58, 0.62),
	&"butt": Vector3(0.9, 1.0, 0.9), &"barrel_staves": Vector3(1.4, 0.24, 1.2),
	&"bucket": Vector3(0.3, 0.3, 0.3),
}
const RAISED: Array[StringName] = []


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	match module:
		&"barrel": _barrel(work, Transform3D.IDENTITY, work.size.y, work.size.x * 0.5, 0.86)
		&"butt": _barrel(work, Transform3D.IDENTITY, work.size.y, work.size.x * 0.5, 0.94)
		&"barrel_down":
			_barrel(
				work,
				Transform3D(
					Basis(Vector3.BACK, PI * 0.5),
					Vector3(work.size.x * 0.5, work.size.z * 0.46, 0.0)
				),
				work.size.x, work.size.z * 0.5, 0.86
			)
		&"barrel_staves": _staves(work)
		&"bucket": _bucket(work)


## Staves and three hoops, open at the top; `waist`: how wide its ends are
## beside its middle.
static func _barrel(
	work: KitWork, frame: Transform3D, high: float, out: float, waist: float
) -> void:
	work.solid(
		frame * Vector3(0.0, high * 0.5, 0.0), Vector3(out * 1.72, high, out * 1.72), KitWork.WOOD,
		frame.basis
	)
	work.reach(
		frame * Vector3(0.0, high * 0.5, 0.0), Vector3(out * 2.05, high, out * 2.05), frame.basis
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.85, 0.8, 0.74)
	var sides: int = 12
	for side: int in sides:
		var rows: Array[PackedVector3Array] = []
		var top: float = 1.0 - (
			by.rng.randf_range(0.05, 0.4) if work.burn > 0.4 and by.rng.randf() < 0.3 else 0.0
		)
		for step: int in 5:
			var share: float = 1.0 - step / 4.0
			var y: float = minf(share, top)
			var wide: float = out * lerpf(waist, 1.0, sin(PI * y))
			var row: PackedVector3Array = PackedVector3Array()
			for edge: float in [0.04, 0.96]:
				var angle: float = TAU * (side + edge) / sides
				row.append(frame * Vector3(sin(angle) * wide, y * high, cos(angle) * wide))
			rows.append(row)
		by.skin(
			rows, true,
			[
				minf(work.burn * 1.6, 1.0), work.burn, work.burn * 0.7, work.burn * 0.5,
				work.burn * 0.4
			],
			Vector2(side * 0.3 + 0.05, by.rng.randf())
		)
	by.tint = Color(0.4, 0.38, 0.36)
	by.box(
		frame * Vector3(0.0, high * 0.3, 0.0), Vector3(out * 1.45, 0.02, out * 1.45), frame.basis
	)
	var hoop: KitMesh = work.mesh(work.fittings)
	hoop.tint = work.iron_tint() * 0.8
	for y: float in [0.1, 0.36, 0.86]:
		var wide: float = out * lerpf(waist, 1.0, sin(PI * y)) + 0.008
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for corner: int in sides + 1:
			var angle: float = TAU * corner / sides
			rows[0].append(frame * Vector3(sin(angle) * wide, y * high + 0.02, cos(angle) * wide))
			rows[1].append(frame * Vector3(sin(angle) * wide, y * high - 0.02, cos(angle) * wide))
		hoop.skin(rows)


## A barrel that burnt until its hoops let go.
static func _staves(work: KitWork) -> void:
	for index: int in 9:
		var angle: float = TAU * index / 9.0 + work.rng.randf_range(-0.3, 0.3)
		var way: Vector3 = Vector3(sin(angle), 0.02, cos(angle))
		var turn: Vector3 = way.rotated(Vector3.UP, work.rng.randf_range(-0.7, 0.7))
		var foot: Vector3 = way * 0.16 + Vector3.UP * work.rng.randf_range(0.03, 0.09)
		work.beam(
			foot, foot + turn * work.rng.randf_range(0.3, 0.5), 0.1, 0.022, turn.cross(Vector3.UP),
			Vector2(work.burn * 0.6, 0.95), false
		)
	for ring: int in 2:
		var middle: Vector3 = Vector3(0.12 * ring, 0.03 + ring * 0.05, 0.1 - ring * 0.16)
		for corner: int in 10:
			var a: float = TAU * corner / 10.0
			var b: float = TAU * (corner + 1) / 10.0
			work.iron(
				middle + Vector3(sin(a), 0.02 * ring * sin(a), cos(a)) * 0.29,
				middle + Vector3(sin(b), 0.02 * ring * sin(b), cos(b)) * 0.29, 0.03, 0.008,
				Vector3.UP, false
			)


static func _bucket(work: KitWork) -> void:
	work.reach(Vector3(0.0, 0.15, 0.0), Vector3(0.36, 0.3, 0.36))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(work.fittings)
	by.tint = work.iron_tint()
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.15, 0.27), Vector2(0.105, 0.02), Vector2(0.02, 0.02)]:
		var row: PackedVector3Array = PackedVector3Array()
		for corner: int in 11:
			var angle: float = TAU * corner / 10.0
			row.append(Vector3(sin(angle) * ring.x, ring.y, cos(angle) * ring.x))
		rows.append(row)
	by.skin(rows, true)
