class_name KitPaving
extends RefCounted
## Small stone laid or stacked by the hundred: kerbs, flags, roof tiles,
## slates.

const MODULES: Dictionary[StringName, Vector3] = {
	&"kerb": Vector3(4.4, 0.16, 0.28), &"kerb_stack": Vector3(2.8, 0.6, 1.9),
	&"flags": Vector3(4.6, 0.05, 3.4), &"tiles": Vector3(1.4, 0.9, 1.0),
	&"slates_down": Vector3(2.4, 0.2, 1.8),
}
const RAISED: Array[StringName] = []
## Long and wide, m.
const FLAG: Vector2 = Vector2(1.12, 0.82)
const CLAY: Color = Color(0.46, 0.25, 0.18)
const SLATE: Color = Color(0.30, 0.32, 0.36)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"kerb": _kerb(work)
		&"kerb_stack": _kerb_stack(work)
		&"flags": _flags(work)
		&"tiles": _tile_stack(work)
		&"slates_down": _slates_down(work)


static func _kerb(work: KitWork) -> void:
	work.reach(Vector3(0.0, 0.0, 0.0), work.size + Vector3(0.1, 0.3, 0.12))
	if not work.is_drawn:
		return
	var count: int = maxi(roundi(work.size.x / FLAG.x), 1)
	for index: int in count:
		if work.rng.randf() < 0.18:
			continue
		var tip: float = work.rng.randf_range(-0.03, 0.03)
		work.dressed(
			Vector3(
				((index + 0.5) / count - 0.5) * work.size.x, 0.02 - absf(tip),
				work.rng.randf_range(-0.04, 0.04)
			),
			Vector3(work.size.x / count - 0.03, work.size.y * 2.0 - 0.06, work.size.z),
			Basis.from_euler(Vector3(tip * 2.0, work.rng.randf_range(-0.03, 0.03), tip)), false
		)


## Kerbstones on edge in rows, laths between them.
static func _kerb_stack(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.2) * 0.5, 0.0),
		Vector3(work.size.x, work.size.y + 0.2, work.size.z), KitWork.STONE
	)
	var layers: int = maxi(roundi(work.size.y / 0.3), 1)
	var rows: int = maxi(roundi(work.size.z / 0.3), 1)
	for layer: int in layers:
		for row: int in rows:
			for half: int in 2:
				if layer == layers - 1 and work.rng.randf() < 0.12:
					continue
				work.dressed(
					Vector3(
						(half - 0.5) * work.size.x * 0.5 + work.rng.randf_range(-0.03, 0.03),
						(layer + 0.5) * work.size.y / layers,
						((row + 0.5) / rows - 0.5) * work.size.z
					),
					Vector3(
						work.size.x * 0.5 - 0.03, work.size.y / layers - 0.03,
						work.size.z / rows - 0.02
					),
					Basis(Vector3.UP, work.rng.randf_range(-0.015, 0.015)), false
				)


## What is left of a paved floor: whole in the middle, broken off and sunk
## toward its edge.
static func _flags(work: KitWork) -> void:
	work.reach(Vector3.ZERO, work.size + Vector3(FLAG.x, 0.14, FLAG.y))
	if not work.is_drawn:
		return
	var columns: int = maxi(roundi(work.size.x / (FLAG.x + 0.05)), 1)
	var rows: int = maxi(roundi(work.size.z / (FLAG.y + 0.05)), 1)
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	for row: int in rows:
		# Each row is laid half a flag on from the last, more or less.
		var shift: float = (row % 2) * 0.5 + by.rng.randf_range(-0.12, 0.12)
		for column: int in columns:
			var at: Vector2 = Vector2(
				(column + 0.25 + shift * 0.5) / columns - 0.5, (row + 0.5) / rows - 0.5
			)
			if (at * 2.0).length_squared() > by.rng.randf_range(0.45, 1.6):
				continue
			var long: float = FLAG.x * by.rng.randf_range(0.8, 1.08)
			var tip: Vector2 = Vector2(
				by.rng.randf_range(-0.018, 0.018), by.rng.randf_range(-0.018, 0.018)
			)
			var turn: Basis = Basis.from_euler(
				Vector3(tip.x, by.rng.randf_range(-0.03, 0.03), tip.y)
			)
			var middle: Vector3 = Vector3(
				at.x * work.size.x, by.rng.randf_range(-0.045, 0.0), at.y * work.size.z
			)
			if by.rng.randf() < 0.22:
				# Cracked across, one half lower than the other.
				for half: float in [-0.25, 0.25]:
					work.dressed(
						middle + Vector3(long * half * 1.03, 0.012 * signf(half), 0.0),
						Vector3(long * 0.49, 0.1, FLAG.y), turn * Basis(Vector3.BACK, half * 0.12),
						false
					)
				continue
			work.dressed(
				middle, Vector3(long, 0.1, FLAG.y * by.rng.randf_range(0.92, 1.03)), turn, false
			)


## Roof tiles on edge, row on row, as they came from the kiln.
static func _tile_stack(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.1) * 0.5, 0.0),
		Vector3(work.size.x, work.size.y + 0.1, work.size.z), KitWork.STONE
	)
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size + Vector3(0.1, 0.12, 0.1))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	var layers: int = maxi(roundi(work.size.y / 0.3), 1)
	for layer: int in layers:
		for row: int in 3:
			var x: float = -work.size.x * 0.5
			while x < work.size.x * 0.5 - 0.02:
				var wide: float = minf(by.rng.randf_range(0.1, 0.3), work.size.x * 0.5 - x)
				if layer < layers - 1 or by.rng.randf() > 0.3:
					by.tint = CLAY * by.rng.randf_range(0.65, 1.0)
					by.burn = work.burn * by.rng.randf_range(0.0, 0.7)
					by.box(
						Vector3(
							x + wide * 0.5, (layer + 0.5) * work.size.y / layers,
							(row - 1) * work.size.z / 3.0
						),
						Vector3(
							wide * 0.94, work.size.y / layers * by.rng.randf_range(0.9, 0.97),
							work.size.z / 3.0 * 0.94
						),
						Basis(Vector3.BACK, by.rng.randf_range(-0.05, 0.05)), KitMesh.Cut.WORN
					)
				x += wide


static func _slates_down(work: KitWork) -> void:
	KitGround.bank(work, Vector3.ZERO, work.size * Vector3(1.0, 0.4, 1.0))
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	for index: int in roundi(work.size.x * work.size.z * 7.0):
		by.tint = SLATE * by.rng.randf_range(0.6, 1.1)
		by.burn = work.burn * by.rng.randf_range(0.0, 0.6)
		var off: Vector2 = Vector2(
			by.rng.randfn(0.0, 0.2), by.rng.randfn(0.0, 0.2)
		).limit_length(0.44)
		by.box(
			Vector3(off.x * work.size.x, by.rng.randf_range(0.03, 0.12), off.y * work.size.z),
			Vector3(by.rng.randf_range(0.16, 0.3), 0.014, by.rng.randf_range(0.2, 0.42)),
			Basis.from_euler(
				Vector3(
					by.rng.randf_range(-0.3, 0.3), by.rng.randf() * TAU,
					by.rng.randf_range(-0.3, 0.3)
				)
			),
			KitMesh.Cut.SHARP, true
		)
