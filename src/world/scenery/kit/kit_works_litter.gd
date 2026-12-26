class_name KitWorksLitter
extends RefCounted
## What lies about on the works yard's ground, too low to be solid: what the
## saws and the masons left, what they put down and never fetched, and what
## has come off the walls since.

const MODULES: Dictionary[StringName, Vector3] = {
	&"chip_spread": Vector3(4.0, 0.12, 3.0), &"spill": Vector3(4.0, 0.28, 2.4),
	&"tools_down": Vector3(2.0, 0.12, 1.4), &"straw_down": Vector3(2.6, 0.1, 2.0),
	&"rope_down": Vector3(1.6, 0.16, 1.6), &"wood_waste": Vector3(3.0, 0.16, 2.2),
}

## Chips to a square metre, and in one place at most.
const CHIPS: float = 16.0
const MOST_CHIPS: int = 190
## Pieces of broken stone to a square metre, and flakes to each of them.
const PIECES: float = 1.4
const FLAKES: float = 2.0


static func build(work: KitWork, module: StringName) -> void:
	work.reach(Vector3.UP * work.size.y * 0.5, work.size)
	if not work.is_drawn:
		return
	match module:
		&"chip_spread": _chips(work)
		&"spill": _spill(work)
		&"tools_down": _tools(work)
		&"straw_down": _straw(work)
		&"rope_down": _rope(work)
		&"wood_waste": _wood(work)


## Flakes and spalls off the chisel, thick in the middle and thin at the rim.
static func _chips(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	by.ash = 0.1
	var count: int = mini(roundi(work.size.x * work.size.z * CHIPS), MOST_CHIPS)
	for index: int in count:
		var off: Vector2 = _strewn(by.rng, 0.21)
		by.tint = work.stone_tint * by.rng.randf_range(0.8, 1.35)
		var rise: float = maxf(1.0 - off.length() / 0.33, 0.0) * work.size.y * 0.2
		_flake(
			by, Vector3(off.x * work.size.x, rise + 0.01, off.y * work.size.z),
			by.rng.randf_range(0.05, 0.13) + 0.14 * pow(by.rng.randf(), 5.0)
		)


## Broken stone of the great walls: a few large pieces among flakes.
static func _spill(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var many: int = roundi(work.size.x * work.size.z * PIECES)
	for index: int in many:
		var off: Vector2 = _strewn(by.rng, 0.22)
		var near: float = 1.0 - off.length() * 2.0
		var long: float = by.rng.randf_range(0.14, 0.3) + near * by.rng.randf_range(0.0, 0.5)
		var tall: float = minf(long * by.rng.randf_range(0.4, 0.7), work.size.y * 0.75)
		KitWorksStone.colour(work, by, 0.6, work.burn * 0.5)
		by.box(
			Vector3(
				off.x * work.size.x, minf(tall * 0.2, work.size.y - tall * 0.62),
				off.y * work.size.z
			),
			Vector3(long, tall, long * by.rng.randf_range(0.5, 0.9)),
			Basis.from_euler(Vector3(
				by.rng.randf_range(-0.16, 0.16), by.rng.randf() * TAU, by.rng.randf_range(
					-0.16, 0.16
				)
			)), KitMesh.Cut.HEWN
		)
	for index: int in roundi(many * FLAKES):
		var off: Vector2 = _strewn(by.rng, 0.26)
		by.tint = work.stone_tint * by.rng.randf_range(0.7, 1.2)
		_flake(
			by, Vector3(
				off.x * work.size.x, 0.02 + 0.05 * maxf(0.6 - off.length() * 2.0, 0.0),
				off.y * work.size.z
			),
			by.rng.randf_range(0.05, 0.16)
		)


## Somewhere on a patch, as shares of it, more of them toward its middle.
static func _strewn(rng: RandomNumberGenerator, spread: float) -> Vector2:
	return Vector2(rng.randfn(0.0, spread), rng.randfn(0.0, spread)).limit_length(0.47)


## A chip: one uneven face, tipped.
static func _flake(by: KitMesh, at: Vector3, wide: float) -> void:
	var frame: Transform3D = KitWorksFloor.flat(
		at, Vector2(
			by.rng.randf_range(-0.3, 0.3), by.rng.randf_range(-0.3, 0.3)
		), by.rng.randf() * TAU
	)
	var points: PackedVector3Array = PackedVector3Array()
	for corner: Vector2 in [
		Vector2(-0.5, 0.5), Vector2(0.5, 0.4), Vector2(0.5, -0.4), Vector2(-0.5, -0.4)
	]:
		var out: Vector2 = corner * wide * by.rng.randf_range(0.45, 1.15)
		points.append(frame * Vector3(out.x, out.y, 0.0))
	by.quad(points[0], points[1], points[2], points[3], Vector2(by.rng.randf(), by.rng.randf()))


## A mason's things where he let them fall: mallet, chisels, a square, a bar.
static func _tools(work: KitWork) -> void:
	var wood: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var spot: Vector3 = Vector3(work.size.x, 0.0, work.size.z) * 0.32
	work.pole(
		spot * Vector3(-1, 0, -1) + Vector3.UP * 0.05,
		spot * Vector3(-0.2, 0, -0.7) + Vector3.UP * 0.03, 0.02, 0.018, Vector2.ZERO, false
	)
	work.pole(
		spot * Vector3(-1.1, 0, -1.25) + Vector3.UP * 0.055,
		spot * Vector3(-0.98, 0, -0.75) + Vector3.UP * 0.055, 0.055, 0.05, Vector2.ZERO, false,
		SceneryMaterials.TIMBER, 8
	)
	var iron: KitMesh = work.mesh(SceneryMaterials.IRON)
	for index: int in 5:
		var at: Vector3 = Vector3(
			iron.rng.randf_range(-0.6, 1.0) * spot.x, 0.014,
			iron.rng.randf_range(-0.2, 1.0) * spot.z
		)
		iron.tint = Color.WHITE * iron.rng.randf_range(0.5, 0.9)
		iron.box(
			at, Vector3(0.022, 0.022, iron.rng.randf_range(0.18, 0.3)),
			Basis(Vector3.UP, iron.rng.randf_range(-0.5, 0.9)), KitMesh.Cut.WORN
		)
	iron.box(
		Vector3(0.0, 0.02, spot.z * 1.15), Vector3(1.35, 0.03, 0.03), Basis(Vector3.UP, 0.12),
		KitMesh.Cut.WORN
	)
	var turn: Basis = Basis(Vector3.UP, 0.7)
	wood.tint = Color.WHITE * 0.8
	wood.box(
		spot * Vector3(0.9, 0, -0.6) + Vector3.UP * 0.012, Vector3(0.6, 0.02, 0.06), turn,
		KitMesh.Cut.SHARP
	)
	wood.box(
		spot * Vector3(0.9, 0, -0.6) + turn * Vector3(-0.27, 0.012, 0.2), Vector3(0.06, 0.02, 0.42),
		turn, KitMesh.Cut.SHARP
	)


## Packing straw, matted where it lay deepest.
static func _straw(work: KitWork) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	for index: int in 130:
		var off: Vector2 = Vector2(by.rng.randfn(0.0, 0.2), by.rng.randfn(0.0, 0.2)).limit_length(
			0.49
		)
		by.tint = Color(1.5, 1.32, 0.95) * by.rng.randf_range(0.55, 1.0)
		var angle: float = by.rng.randf() * TAU
		var way: Vector3 = Vector3(
			cos(angle), by.rng.randf_range(-0.12, 0.2), sin(angle)
		) * by.rng.randf_range(0.12, 0.3)
		var across: Vector3 = Vector3(-sin(angle), 0.0, cos(angle)) * 0.009
		var at: Vector3 = Vector3(
			off.x * work.size.x, 0.02 + work.size.y * 0.55 * maxf(
				0.7 - off.length() * 2.0, 0.0
			), off.y * work.size.z
		)
		by.quad(
			at - way + across, at - way - across, at + way - across, at + way + across,
			Vector2(0.3, 0.3)
		)


## A coil that somebody dropped, its end run out.
static func _rope(work: KitWork) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(1.15, 1.02, 0.82) * 0.8
	var path: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var wide: float = minf(work.size.x, work.size.z) * 0.36
	for index: int in 44:
		var turn: float = index * TAU / 10.0
		var off: float = wide * (0.62 + 0.3 * sin(index * 0.77)) + index * 0.0012
		path.append(
			Vector3(
				cos(turn) * off, 0.02 + 0.09 * index / 44.0 * (0.6 + 0.4 * sin(index * 1.9)),
				sin(turn) * off
			)
		)
		radii.append(0.014)
	for index: int in 7:
		path.append(path[-1] + Vector3(0.16, -0.012, 0.05 * sin(index * 1.4)))
		path[-1].y = maxf(path[-1].y, 0.015)
		radii.append(0.014)
	by.tube(path, radii, 3)


## Offcuts, wedges and split boards under the saw's dust.
static func _wood(work: KitWork) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	for index: int in 34:
		var off: Vector2 = Vector2(by.rng.randfn(0.0, 0.2), by.rng.randfn(0.0, 0.2)).limit_length(
			0.45
		)
		var long: float = by.rng.randf_range(0.15, 0.5) + (0.6 if index < 4 else 0.0)
		var wide: float = by.rng.randf_range(0.05, 0.17)
		by.tint = Color.WHITE * by.rng.randf_range(0.65, 1.2)
		by.burn = work.burn * by.rng.randf_range(0.0, 1.0)
		by.box(
			Vector3(off.x * work.size.x, by.rng.randf_range(0.025, 0.08), off.y * work.size.z),
			Vector3(wide, by.rng.randf_range(0.02, 0.06), long),
			Basis.from_euler(
				Vector3(
					by.rng.randf_range(-0.12, 0.12), by.rng.randf() * TAU,
					by.rng.randf_range(-0.2, 0.2)
				)
			),
			KitMesh.Cut.WORN, true, KitPhoto.board(by.rng, wide, long)
		)
