class_name KitIron
extends RefCounted
## Things of iron on legs or alone: the water tank, oil drums, the plate and
## beam of a weighbridge.

const MODULES: Dictionary[StringName, Vector3] = {
	&"tank": Vector3(5.4, 11.0, 4.8), &"drum": Vector3(0.6, 0.9, 0.6),
	&"drum_down": Vector3(0.9, 0.6, 0.6), &"drums": Vector3(1.26, 0.9, 1.26),
	&"weigh_plate": Vector3(3.6, 0.08, 2.2),
	&"weigh_post": Vector3(1.2, 1.2, 0.4),
}
const RAISED: Array[StringName] = []
## Half as wide as an oil drum is, m.
const DRUM: float = 0.3
## Share of the tank's height that is legs.
const LEGS: float = 0.735


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"tank": _tank(work)
		&"drum": _drum(work, Transform3D.IDENTITY, work.size.y, work.size.z * 0.5)
		&"drum_down":
			_drum(
				work,
				Transform3D(
					Basis(Vector3.BACK, PI * 0.5),
					Vector3(work.size.x * 0.5, work.size.z * 0.46, 0.0)
				),
				work.size.x, work.size.z * 0.5
			)
		&"drums": _drums(work)
		&"weigh_plate": _plate(work)
		&"weigh_post": _weigh_post(work)


## Riveted plates on a braced trestle, one plate sprung, a pipe down one leg.
static func _tank(work: KitWork) -> void:
	var legs: float = work.size.y * LEGS
	var out: Vector2 = Vector2(work.size.x * 0.39, work.size.z * 0.44)
	var burnt: float = work.burn
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x * out.x * 1.1, -0.3, z * out.y * 1.1),
				Vector3(x * out.x, legs - 0.25, z * out.y), 0.34, 0.34, Vector3.RIGHT,
				Vector2(burnt * 0.4, burnt)
			)
			work.dressed(
				Vector3(x * out.x * 1.1, 0.06, z * out.y * 1.1), Vector3(0.8, 0.5, 0.8),
				Basis.IDENTITY, false
			)
	# None so low that somebody under the tank would have to duck to get out.
	for y: float in [0.31, 0.6, 0.9]:
		var wide: float = lerpf(1.1, 1.0, y)
		for side: float in [-1.0, 1.0]:
			work.beam(
				Vector3(-out.x * wide, legs * y, side * out.y * wide),
				Vector3(out.x * wide, legs * y, side * out.y * wide), 0.18, 0.16, Vector3.UP
			)
			work.beam(
				Vector3(side * out.x * wide, legs * y, -out.y * wide),
				Vector3(side * out.x * wide, legs * y, out.y * wide), 0.18, 0.16, Vector3.UP
			)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-out.x * 1.05, legs * 0.33, side * out.y * 1.06),
			Vector3(out.x * 1.03, legs * 0.58, side * out.y * 1.03), 0.14, 0.1, Vector3.UP
		)
		work.beam(
			Vector3(out.x * 1.03, legs * 0.62, side * out.y * 1.03),
			Vector3(-out.x, legs * 0.88, side * out.y), 0.14, 0.1, Vector3.UP
		)
	for index: int in 5:
		var z: float = (index / 4.0 - 0.5) * work.size.z
		work.beam(
			Vector3(-work.size.x * 0.52, legs - 0.12, z),
			Vector3(work.size.x * 0.52, legs - 0.12, z), 0.18, 0.26, Vector3.BACK
		)
	var tall: float = work.size.y - legs
	work.solid(
		Vector3(0.0, legs + tall * 0.5, 0.0), Vector3(work.size.x, tall, work.size.z), KitWork.METAL
	)
	_plates(work, legs, tall)
	work.pole(
		Vector3(out.x + 0.35, legs, out.y * 0.4), Vector3(out.x + 0.5, 0.36, out.y * 0.4), 0.09,
		0.09, Vector2(0.2, 0.2), true, SceneryMaterials.IRON, 7
	)
	work.pole(
		Vector3(out.x + 0.5, 0.36, out.y * 0.4), Vector3(out.x + 1.0, 0.28, out.y * 0.4), 0.09,
		0.09, Vector2(0.2, 0.2), false, SceneryMaterials.IRON, 7
	)


static func _plates(work: KitWork, foot: float, tall: float) -> void:
	work.reach(
		Vector3(0.0, foot + tall * 0.5, 0.0),
		Vector3(work.size.x + 0.3, tall + 0.2, work.size.z + 0.3)
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	for side: int in 4:
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		var wide: float = work.size.x if side % 2 == 0 else work.size.z
		var out: float = (work.size.z if side % 2 == 0 else work.size.x) * 0.5
		for column: int in 4:
			for row: int in 2:
				by.tint = Color(0.8, 0.72, 0.66) * by.rng.randf_range(0.55, 0.95)
				by.burn = work.burn * by.rng.randf_range(0.1, 0.5) * (1.0 if row == 0 else 0.6)
				var is_sprung: bool = side == 0 and column == 2 and row == 0
				var tip: float = -0.16 if is_sprung else by.rng.randf_range(-0.008, 0.008)
				by.box(
					turn * Vector3(
						((column + 0.5) / 4.0 - 0.5) * wide, foot + (row + 0.5) * tall * 0.5,
						out - (0.0 if not is_sprung else -0.06)
					),
					Vector3(wide * 0.25 - 0.015, tall * 0.5 - 0.015, 0.03),
					turn * Basis(Vector3.RIGHT, tip), KitMesh.Cut.WORN, true
				)
		by.tint = Color(0.6, 0.52, 0.47)
		by.burn = work.burn * 0.3
		for edge: float in [0.0, 0.5, 1.0]:
			by.box(
				turn * Vector3(0.0, foot + tall * edge, out + 0.03),
				Vector3(wide + 0.1, 0.09, 0.07), turn, KitMesh.Cut.SHARP, true
			)
		for column: int in 3:
			by.box(
				turn * Vector3((column - 1) * wide * 0.25, foot + tall * 0.5, out + 0.025),
				Vector3(0.07, tall, 0.05), turn
			)
	by.tint = Color(0.35, 0.32, 0.3)
	by.box(
		Vector3(0.0, foot + 0.05, 0.0), Vector3(work.size.x - 0.05, 0.05, work.size.z - 0.05),
		Basis.IDENTITY, KitMesh.Cut.SHARP, true
	)
	# It is open; a hand of ash lies where there was water.
	by.box(
		Vector3(0.0, foot + tall * 0.62, 0.0), Vector3(work.size.x - 0.1, 0.05, work.size.z - 0.1)
	)


## Four of them stood close together: too close for anybody to get between, so
## one box.
static func _drums(work: KitWork) -> void:
	work.solid(Vector3.UP * work.size.y * 0.5, work.size - Vector3(0.08, 0.0, 0.08), KitWork.METAL)
	for spot: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at: Vector2 = spot * (work.size.x * 0.5 - DRUM)
		var askew: Vector3 = Vector3(work.rng.randf() * 0.02, 0.0, work.rng.randf() * 0.02)
		_drum(
			work,
			Transform3D(
				Basis(Vector3.UP, work.rng.randf() * TAU), Vector3(at.x, 0.0, at.y) + askew
			),
			work.size.y, DRUM, false
		)


static func _drum(
	work: KitWork, frame: Transform3D, high: float, out: float, is_solid: bool = true
) -> void:
	if is_solid:
		work.solid(
			frame * Vector3(0.0, high * 0.5, 0.0), Vector3(out * 1.76, high, out * 1.76),
			KitWork.METAL, frame.basis
		)
	work.reach(
		frame * Vector3(0.0, high * 0.5, 0.0), Vector3(out * 2.1, high, out * 2.1), frame.basis
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = KitRoof.RUST[work.shape % KitRoof.RUST.size()] * 0.8
	by.burn = work.burn * 0.4
	var rows: Array[PackedVector3Array] = []
	var dent: float = by.rng.randf_range(0.02, 0.07)
	for ring: Vector2 in [
		Vector2(0.02, 0.97), Vector2(0.94, 0.97), Vector2(1.0, 1.0), Vector2(1.0, 0.98), Vector2(0.96, 0.95), Vector2(0.96, 0.7),
		Vector2(1.03, 0.67), Vector2(0.96, 0.64), Vector2(0.96, 0.36), Vector2(1.03, 0.33), Vector2(0.96, 0.3), Vector2(0.96, 0.0),
	]:
		var row: PackedVector3Array = PackedVector3Array()
		for corner: int in 13:
			var angle: float = TAU * corner / 12.0
			var wide: float = ring.x * out - (
				dent if corner % 12 in [4, 5] and ring.y < 0.95 else 0.0
			)
			row.append(frame * Vector3(sin(angle) * wide, ring.y * high, cos(angle) * wide))
		rows.append(row)
	by.skin(rows)


static func _plate(work: KitWork) -> void:
	for side: float in [-1.0, 1.0]:
		work.dressed(
			Vector3(0.0, -0.06, side * (work.size.z * 0.5 + 0.14)),
			Vector3(work.size.x + 0.5, 0.24, 0.26), Basis.IDENTITY, false
		)
		work.dressed(
			Vector3(side * (work.size.x * 0.5 + 0.13), -0.06, 0.0),
			Vector3(0.24, 0.24, work.size.z), Basis.IDENTITY, false
		)
	for index: int in 3:
		var x: float = (index - 1) * work.size.x / 3.0
		work.iron(
			Vector3(x, 0.03 - index * 0.008, -work.size.z * 0.5),
			Vector3(x, 0.03 - index * 0.008, work.size.z * 0.5), work.size.x / 3.0 - 0.02, 0.05,
			Vector3.RIGHT, false
		)
	for index: int in 6:
		var z: float = ((index + 0.5) / 6.0 - 0.5) * work.size.z
		work.iron(
			Vector3(-work.size.x * 0.48, 0.055, z), Vector3(work.size.x * 0.48, 0.055, z), 0.03,
			0.012, Vector3.BACK, false
		)


## The post with the beam and its last weight. Only the post is solid: an
## animal has to get at whoever stands on it.
static func _weigh_post(work: KitWork) -> void:
	work.beam(Vector3.DOWN * 0.3, Vector3(0.0, work.size.y * 0.8, 0.0), 0.26, 0.3)
	work.beam(
		Vector3(-0.2, work.size.y * 0.8, 0.0), Vector3(0.2, work.size.y * 0.8, 0.0), 0.36, 0.08,
		Vector3.BACK, Vector2(-1.0, -1.0), false
	)
	work.iron(
		Vector3(0.0, work.size.y * 0.8, 0.0), Vector3(0.0, work.size.y * 0.94, 0.0), 0.08, 0.08,
		Vector3.RIGHT, false
	)
	var tilt: Vector3 = Vector3(cos(0.16), sin(0.16), 0.0) * work.size.x * 0.5
	var pivot: Vector3 = Vector3(0.0, work.size.y * 0.92, 0.0)
	work.iron(pivot - tilt, pivot + tilt * 0.6, 0.07, 0.03, Vector3.UP, false)
	work.iron(
		pivot - tilt * 0.7 - Vector3.UP * 0.02, pivot - tilt * 0.7 - Vector3.UP * 0.2, 0.14, 0.14,
		Vector3.RIGHT, false
	)
	work.pole(
		pivot + tilt * 0.58, pivot + tilt * 0.58 - Vector3.UP * 0.35, 0.012, 0.012,
		Vector2(0.1, 0.1), false, SceneryMaterials.IRON, 4
	)
