class_name KitRoof
extends RefCounted
## What still lies on a roof or has come off it: corrugated sheets, whole
## rows of them or one hanging by its last nails, and slates in patches.

const MODULES: Dictionary[StringName, Vector3] = {
	&"sheets": Vector3(4.0, 2.4, 2.8), &"sheet": Vector3(0.9, 0.08, 2.4),
	&"sheet_hanging": Vector3(0.9, 2.2, 0.3), &"sheet_leaning": Vector3(0.9, 1.9, 0.8),
	&"slates": Vector3(3.0, 2.0, 2.4),
}
const RAISED: Array[StringName] = [&"sheets", &"sheet_hanging", &"slates"]
const SHEET_WIDE: float = 0.86
const WAVES: int = 5
const WAVE_HIGH: float = 0.022
const RUST: Array[Color] = [
	Color(0.62, 0.60, 0.58), Color(0.78, 0.62, 0.52), Color(0.48, 0.46, 0.46), Color(0.86, 0.66, 0.52),
]


static func build(work: KitWork, module: StringName) -> void:
	var half: Vector3 = work.size * 0.5
	match module:
		&"sheets": _row(work)
		&"slates": _slates(work)
		&"sheet":
			sheet(
				work, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)),
				Vector2(work.size.x, work.size.z), 0.05
			)
		&"sheet_hanging":
			sheet(
				work, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.08), Vector3(0.0, half.y, 0.0)),
				Vector2(work.size.x, work.size.y), 0.12
			)
		&"sheet_leaning":
			var lean: float = atan2(work.size.y, work.size.z)
			sheet(
				work, Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0.0, half.y, 0.0)),
				Vector2(work.size.x, Vector2(work.size.y, work.size.z).length()), 0.06
			)


## Rows of sheets lapped over each other up a slope that climbs toward -z, as
## `rafters` does: `size` along the ridge, up, across. Some have slid, some
## are gone.
static func _row(work: KitWork) -> void:
	var slope: float = atan2(work.size.y, work.size.z)
	var long: float = Vector2(work.size.y, work.size.z).length()
	var count: int = maxi(roundi(work.size.x / SHEET_WIDE), 1)
	var turn: Basis = Basis(Vector3.RIGHT, slope)
	var courses: int = 2 if long > 2.9 else 1
	for index: int in count:
		for course: int in courses:
			if work.rng.randf() < 0.2:
				continue
			var tall: float = long / courses + (0.15 if courses > 1 else 0.0)
			var slip: float = work.rng.randf_range(0.0, 0.08)
			var twist: float = work.rng.randf_range(-0.012, 0.012)
			if work.rng.randf() < 0.14:
				slip = work.rng.randf_range(0.25, 0.7)
				twist = work.rng.randf_range(-0.12, 0.12)
			var up: float = (course + 0.5) / courses - 0.5
			var at: Vector3 = Vector3(
				((index + 0.5) / count - 0.5) * work.size.x, work.size.y * 0.5, 0.0
			)
			at += turn * Vector3(0.0, 0.16 + 0.02 * course + 0.008 * (index % 2), -up * long + slip)
			sheet(
				work, Transform3D(turn * Basis(Vector3.UP, twist), at),
				Vector2(work.size.x / count + 0.05, tall), work.rng.randf_range(0.0, 0.05)
			)


## One sheet, its ridges along z of `frame`, seen from both sides; `curl`: how
## far a corner of it has been lifted, m.
static func sheet(work: KitWork, frame: Transform3D, measure: Vector2, curl: float) -> void:
	work.solid(frame.origin, Vector3(measure.x, 0.05, measure.y), KitWork.METAL, frame.basis)
	work.reach(frame.origin, Vector3(measure.x, 0.1 + curl * 2.0, measure.y), frame.basis)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = RUST[by.rng.randi() % RUST.size()] * by.rng.randf_range(0.7, 1.0)
	by.ash = work.ash * 0.5
	var rows: Array[PackedVector3Array] = []
	var burns: PackedFloat32Array = PackedFloat32Array()
	var corner: Vector2 = Vector2(
		1.0 if by.rng.randf() < 0.5 else -1.0, 1.0 if by.rng.randf() < 0.5 else -1.0
	)
	for row: int in 4:
		var z: float = row / 3.0 - 0.5
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in WAVES * 2 + 1:
			var x: float = float(column) / (WAVES * 2) - 0.5
			var lift: float = maxf(x * corner.x + z * corner.y - 0.25, 0.0) * curl * 1.4
			points.append(
				frame * Vector3(
					x * measure.x, (WAVE_HIGH if column % 2 == 0 else -WAVE_HIGH) + lift,
					z * measure.y
				)
			)
		rows.append(points)
		burns.append(work.burn * by.rng.randf_range(0.0, 0.55))
	by.skin(rows, true, burns)


## Slates still nailed to their battens, up a slope as `sheets`: the patch is
## torn all round and lets the sky through where some have slipped.
static func _slates(work: KitWork) -> void:
	var slope: float = atan2(work.size.y, work.size.z)
	var long: float = Vector2(work.size.y, work.size.z).length()
	var turn: Basis = Basis(Vector3.RIGHT, slope)
	var middle: Vector3 = Vector3(0.0, work.size.y * 0.5, 0.0)
	work.solid(
		middle + turn.y * 0.12, Vector3(work.size.x * 0.92, 0.1, long * 0.92), KitWork.STONE, turn
	)
	work.reach(middle, Vector3(work.size.x, 0.4, long), turn)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	var courses: int = maxi(roundi(long / 0.36), 1)
	var across: int = maxi(roundi(work.size.x / 0.42), 1)
	for course: int in courses:
		var up: float = (course + 0.5) / courses - 0.5
		var batten: Vector3 = middle + turn * Vector3(0.0, 0.08, -up * long)
		work.beam(
			batten - Vector3.RIGHT * work.size.x * 0.48,
			batten + Vector3.RIGHT * work.size.x * 0.48, 0.05, 0.03, turn.z,
			Vector2(work.burn, 0.9), false
		)
		for index: int in across:
			var side: float = (index + 0.5 + 0.5 * (course % 2)) / across - 0.5
			if maxf(absf(side), absf(up)) > by.rng.randf_range(0.4, 0.62) or by.rng.randf() < 0.06:
				continue
			var slip: float = 0.0 if by.rng.randf() > 0.1 else by.rng.randf_range(0.05, 0.16)
			by.tint = KitPaving.SLATE * by.rng.randf_range(0.62, 1.1)
			by.burn = work.burn * by.rng.randf_range(0.0, 0.6)
			by.box(
				middle + turn * Vector3(
					side * work.size.x, 0.125 + by.rng.randf_range(0.0, 0.015), -up * long + slip
				),
				Vector3(work.size.x / across - 0.012, 0.016, long / courses * 1.4),
				turn * Basis(Vector3.RIGHT, -0.045) * Basis(Vector3.UP, slip * 0.9),
				KitMesh.Cut.SHARP
			)
