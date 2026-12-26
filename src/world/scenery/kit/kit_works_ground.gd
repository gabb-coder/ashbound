class_name KitWorksGround
extends RefCounted
## What is let into the works yard's ground or grows out of it, for the open
## lanes where nothing may stand: rails flush among setts, planks laid for a
## barrow, a drain, dead grass and moss in the joints and along the walls, and
## a ladder and a wheel left lying. All of it is drawn only.

const MODULES: Dictionary[StringName, Vector3] = {
	&"rails_set": Vector3(4.4, 0.05, 1.9), &"barrow_run": Vector3(7.2, 0.05, 0.75),
	&"drain_cover": Vector3(1.2, 0.05, 0.9), &"joint_growth": Vector3(4.0, 0.12, 4.0),
	&"wall_growth": Vector3(3.0, 0.24, 0.55), &"ladder_down": Vector3(4.4, 0.12, 0.56),
	&"wheel_down": Vector3(1.3, 0.14, 1.3),
}
## Across the track without its bend, m: what `size.z` has over this is how far
## the middle of it lies off the line between its ends, toward +z.
const TRACK: float = 1.9
const RAIL_AT: float = KitWorksTram.GAUGE
## The rows of setts across the track, from and to, m from its middle.
const SETTS: PackedVector2Array = [
	Vector2(-0.93, -0.69), Vector2(-0.68, -0.44), Vector2(-0.32, -0.11), Vector2(-0.1, 0.1),
	Vector2(0.11, 0.32), Vector2(0.44, 0.68), Vector2(0.69, 0.93),
]
const SETT_LONG: float = 0.4
## Darker than the flags round them: basalt, so that the line reads from afar.
const SETT_TONE: float = 0.62
## Where on SceneryMaterials.PLANTS' picture short grass, long grass and what
## lies flat are, as shares of it (tools/models/paint_plants.py, CELLS).
const GRASS: Array[Rect2] = [
	Rect2(0.06, 0.02, 0.4, 0.228), Rect2(0.55, 0.03, 0.42, 0.218),
]
const LITTER: Rect2 = Rect2(0.01, 0.51, 0.23, 0.23)
## Bleached, rusty, and dark with what moss the fire left.
const GROWTH: Array[Color] = [
	Color(0.66, 0.7, 0.8), Color(0.45, 0.45, 0.47), Color(0.4, 0.47, 0.42),
]
const TUFTS: float = 3.4
## Lower than this none of it stands up, m.
const LEAST_STANDING: float = 0.1
const TUFTS_AT_A_WALL: float = 7.0
## A cart wheel's rim is put together from so many pieces; two to a spoke.
const FELLOES: int = 16


static func build(work: KitWork, module: StringName) -> void:
	work.reach(Vector3.UP * work.size.y * 0.5, work.size)
	if not work.is_drawn:
		return
	match module:
		&"rails_set": _rails(work)
		&"barrow_run": _run(work)
		&"drain_cover": _drain(work)
		&"joint_growth": _growth(work, TUFTS * work.size.x * work.size.z, false)
		&"wall_growth": _growth(work, TUFTS_AT_A_WALL * work.size.x, true)
		&"ladder_down": _ladder(work)
		&"wheel_down": _wheel(work)


## Two rails with their heads level with the setts they lie in. Setts are gone
## in places, more of them toward the edge, and the ground shows.
static func _rails(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	by.ash = 0.6
	var long: float = work.size.x
	var bend: float = maxf(work.size.z - TRACK, 0.0)
	var rows: int = roundi(long / SETT_LONG)
	var bare: float = by.rng.randf_range(-0.5, 0.5)
	for row: int in rows:
		var share: float = (row + 0.5) / rows - 0.5
		for index: int in SETTS.size():
			var cell: Vector2 = SETTS[index]
			var off: float = absf(cell.x + cell.y) * 0.5
			var gone: float = 0.08 + off * 0.34 + maxf(0.6 - absf(share - bare) * 3.0, 0.0)
			if by.rng.randf() < gone:
				continue
			KitWorksStone.colour(work, by, 0.5)
			by.tint *= SETT_TONE
			var frame: Transform3D = KitWorksFloor.flat(
				_on(share, (cell.x + cell.y) * 0.5, long, bend)
				+ Vector3.UP * by.rng.randf_range(-0.012, 0.004),
				Vector2(by.rng.randf_range(-0.03, 0.03), by.rng.randf_range(-0.03, 0.03)),
				_yaw(share, long, bend)
			)
			var half: Vector2 = Vector2(
				SETT_LONG * by.rng.randf_range(0.43, 0.49), (cell.y - cell.x) * 0.5
			)
			KitWorksStone.stone(by, frame, [
				Vector2(-half.x, half.y), half, Vector2(half.x, -half.y), -half,
			], 0.024, false, 0.006, 0.03)
	const PIECES: int = 4
	for side: float in [-1.0, 1.0]:
		for piece: int in PIECES:
			var from: Vector3 = _on(float(piece) / PIECES - 0.5, side * RAIL_AT, long, bend)
			var to: Vector3 = _on((piece + 1.0) / PIECES - 0.5, side * RAIL_AT, long, bend)
			work.iron(
				from + Vector3.UP * (work.size.y - 0.045), to + Vector3.UP * (work.size.y - 0.045),
				0.06, 0.09, Vector3.BACK, false
			)


## `share` of the way along (-0.5 to 0.5), `off` to the side of the middle.
static func _on(share: float, off: float, long: float, bend: float) -> Vector3:
	return Vector3(share * long, 0.0, off + bend * (0.5 - 4.0 * share * share))


static func _yaw(share: float, long: float, bend: float) -> float:
	return atan(8.0 * bend * share / long)


## Planks end to end so that a barrow's wheel does not sink in, two abreast,
## none quite in line; one has split.
static func _run(work: KitWork) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.ash = 0.5
	var many: int = maxi(roundi(work.size.x / 2.4), 1)
	var long: float = work.size.x / many
	for index: int in many:
		for side: float in [-1.0, 1.0]:
			if by.rng.randf() < 0.1:
				continue
			by.tint = Color.WHITE * by.rng.randf_range(0.6, 1.15)
			by.burn = work.burn * by.rng.randf_range(0.0, 0.6)
			by.box(
				Vector3(
					((index + 0.5) / many - 0.5) * work.size.x, work.size.y - 0.032,
					side * work.size.z * 0.24 + by.rng.randf_range(-0.03, 0.03)
				),
				Vector3(long * by.rng.randf_range(0.86, 0.99), 0.05, 0.27),
				Basis(Vector3.UP, by.rng.randf_range(-0.025, 0.025)), KitMesh.Cut.WORN, false,
				KitPhoto.board(by.rng, 0.27, long)
			)


## An iron grate in a frame of stone, the dark under it.
static func _drain(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var half: Vector3 = work.size * 0.5
	by.ash = 0.4
	for side: float in [-1.0, 1.0]:
		KitWorksStone.colour(work, by, 0.7)
		by.box(
			Vector3(0.0, 0.0, side * (half.z - 0.09)), Vector3(work.size.x, 0.07, 0.18),
			Basis.IDENTITY, KitMesh.Cut.WORN
		)
		by.box(
			Vector3(side * (half.x - 0.09), 0.0, 0.0), Vector3(0.18, 0.066, work.size.z - 0.37),
			Basis.IDENTITY, KitMesh.Cut.WORN
		)
	by.tint = Color.WHITE * 0.05
	by.ash = 0.0
	by.box(Vector3.ZERO, Vector3(work.size.x - 0.3, 0.02, work.size.z - 0.3))
	for index: int in 9:
		var x: float = ((index + 0.5) / 9.0 - 0.5) * (work.size.x - 0.4)
		work.iron(
			Vector3(x, 0.022, -half.z + 0.17), Vector3(x, 0.022, half.z - 0.17), 0.035, 0.025,
			Vector3.RIGHT, false
		)


## Tufts of three cards that lean apart, and dead stuff blown together between them:
## along the foot of a wall (at -z), or anywhere on a patch, thicker in places.
static func _growth(work: KitWork, many: float, is_at_wall: bool) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.PLANTS)
	by.ash = 0.0
	var size: Vector3 = work.size
	var is_low: bool = size.y < LEAST_STANDING
	var thick: Vector2 = Vector2(by.rng.randf_range(-0.3, 0.3), by.rng.randf_range(-0.3, 0.3))
	for index: int in roundi(many):
		var share: Vector2 = Vector2(by.rng.randf() - 0.5, by.rng.randf() - 0.5)
		if is_at_wall:
			share.y = 0.45 * absf(by.rng.randf() * by.rng.randf()) * 2.0 - 0.42
		# In the joints of a floor nearly all over; on open ground in one swathe.
		var off: float = share.distance_to(thick)
		var near: float = clampf(1.15 - off * 1.4, 0.2, 1.0)
		if not is_low and not is_at_wall:
			near = clampf(1.3 - off * 2.4, 0.05, 1.0)
		if by.rng.randf() > near:
			continue
		var high: float = size.y * by.rng.randf_range(0.5, 0.98) * lerpf(0.7, 1.0, near)
		# Too low to stand up it is a mat of moss and straw. Higher up some of it
		# stands in one: alone on gravel a mat looks stuck on.
		var is_mat: bool = by.rng.randf() < 0.18 or is_low
		var wide: float = minf(high * by.rng.randf_range(1.3, 2.2), 0.55)
		if is_mat:
			wide = by.rng.randf_range(0.3, 0.75 if is_low else 0.5)
		var room: float = wide * (sqrt(2.0) if is_mat else 1.3)
		var at: Vector3 = Vector3(
			share.x * (size.x - room), -0.01, share.y * (size.z if is_at_wall else size.z - room)
		)
		var grown: float = by.rng.randf()
		by.tint = GROWTH[0 if grown < 0.55 else (1 if grown < 0.75 else 2)]
		by.tint *= by.rng.randf_range(0.6, 1.05)
		if is_mat:
			_lying(by, at + Vector3.UP * 0.03, wide)
			if is_low:
				continue
			wide *= 0.8
		var turn: float = by.rng.randf() * TAU
		for leaf: int in 3:
			# Seen from above, cards that stood up would be a star.
			var along: Vector3 = Vector3(cos(turn), 0.0, sin(turn)) * wide * 0.5
			var up: Vector3 = Vector3(-along.z, 0.0, along.x).normalized() * high * (
				by.rng.randf_range(0.3, 0.9)
			)
			if is_at_wall:
				along.z = clampf(along.z, -0.06, 0.12)
				up.z = absf(up.z)
			up.y = high
			by.card(
				at - along + up, at + along + up, at + along, at - along,
				GRASS[by.rng.randi() % GRASS.size()]
			)
			turn += TAU / 3.0 + by.rng.randf_range(-0.4, 0.4)


## Straw and leaves flat on the ground.
static func _lying(by: KitMesh, at: Vector3, wide: float) -> void:
	var turn: float = by.rng.randf() * TAU
	var right: Vector3 = Vector3(cos(turn), 0.0, sin(turn)) * wide * 0.5
	var down: Vector3 = Vector3(-sin(turn), 0.0, cos(turn)) * wide * 0.5
	by.card(
		at - right - down, at + right - down, at + right + down, at - right + down,
		LITTER
	)


static func _ladder(work: KitWork) -> void:
	KitWorksHuts.ladder(
		work, Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), Vector3.UP * 0.05),
		work.size.x, work.size.z, true
	)


## A cart's wheel on its side, an iron tyre round it.
static func _wheel(work: KitWork) -> void:
	# So thin a tyre is not worth a draw of its own wherever a wheel lies.
	work.fittings = SceneryMaterials.TIMBER
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var out: float = work.size.x * 0.5
	var tip: Basis = Basis.from_euler(Vector3(0.03, 0.0, 0.025))
	for part: int in FELLOES:
		var turn: Basis = tip * Basis(Vector3.UP, TAU * part / FELLOES)
		by.tint = Color.WHITE * by.rng.randf_range(0.36, 0.6)
		by.box(
			turn * Vector3(0.0, 0.055, out - 0.06), Vector3(TAU * out / FELLOES, 0.055, 0.07), turn,
			KitMesh.Cut.SHARP
		)
		if part % 2 == 1 or part % 8 == 6:
			continue
		by.box(
			turn * Vector3(0.0, 0.06, out * 0.5), Vector3(0.042, 0.038, out - 0.12), turn,
			KitMesh.Cut.WORN
		)
		work.iron(
			turn * Vector3(-PI * out / FELLOES, 0.055, out - 0.02),
			turn * Vector3(PI * out / FELLOES, 0.055, out - 0.02), 0.065, 0.012, Vector3.UP, false
		)
	work.pole(
		tip * Vector3(0.0, 0.0, 0.0), tip * Vector3(0.0, 0.12, 0.0), 0.12, 0.1, Vector2.ZERO, false,
		SceneryMaterials.TIMBER, 8
	)
