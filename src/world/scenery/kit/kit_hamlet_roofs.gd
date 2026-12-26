class_name KitHamletRoofs
extends RefCounted
## The roofs of the houses: whole slopes of slates that have begun to sag, and
## slopes most of which has slid off and left its rafters standing. `size`:
## along the ridge, how high it climbs and how far across; it climbs toward -z
## and its foot is at +z, y 0, where its underside meets the wall. Laid in
## blue slates or in brown flags of stone.

const MODULES: Dictionary[StringName, Vector3] = {
	&"slated": Vector3(6.95, 3.4, 3.1), &"slated_torn": Vector3(6.95, 3.4, 3.1),
	&"flagged": Vector3(6.95, 3.4, 3.1), &"flagged_torn": Vector3(6.95, 3.4, 3.1),
}
const RAISED: Array[StringName] = [
	&"slated", &"slated_torn", &"flagged", &"flagged_torn",
]
## What each is tinted, new slates and old ones with moss on them.
const BLUE: Color = Color(0.53, 0.53, 0.54)
const FLAGS: Color = Color(0.66, 0.60, 0.50)
## Of slates and battens together, and of the rafters under them, m.
const SLATES: float = 0.10
const RAFTERS: float = 0.13
## How far the middle of a slope has sunk, m.
const SAG: float = 0.07
## Of a torn slope: how wide a strip is that goes together, m, and what share
## of the slope is still whole before it begins to go.
const STRIP: float = 0.7
const WHOLE: Vector2 = Vector2(0.3, 0.55)
## Rafters stand about so far apart, m.
const APART: float = 1.1
const BATTENS: int = 4
## So much of the ash that lies on level things stays on a steep roof: in the
## laps, where the photo is deep.
const DUST: float = 0.34


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"slated", &"flagged": _slope(work, module == &"flagged")
		&"slated_torn", &"flagged_torn": _torn(work, module == &"flagged_torn")


## The frame of a slope: x along the ridge, y out of the roof, z down it.
static func _plane(work: KitWork) -> Transform3D:
	var down: Vector3 = Vector3(0.0, -work.size.y, work.size.z).normalized()
	return Transform3D(
		Basis(Vector3.RIGHT, down.cross(Vector3.RIGHT), down),
		Vector3(0.0, work.size.y * 0.5, 0.0)
	)


static func _long(work: KitWork) -> float:
	return Vector2(work.size.y, work.size.z).length()


static func _tint(work: KitWork, is_stone: bool) -> Color:
	var usual: Color = FLAGS if is_stone else BLUE
	return usual * [1.0, 0.86, 1.08, 0.94][work.shape % 4]


static func _slope(work: KitWork, is_stone: bool) -> void:
	var plane: Transform3D = _plane(work)
	var half: Vector2 = Vector2(work.size.x, _long(work)) * 0.5
	work.solid(
		plane * Vector3(0.0, (SLATES - RAFTERS) * 0.5, 0.0),
		Vector3(work.size.x, SLATES + RAFTERS, half.y * 2.0), KitWork.STONE, plane.basis
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.SLATES)
	by.tint = _tint(work, is_stone)
	by.ash = DUST
	by.burn = work.burn * 0.3
	var columns: int = maxi(roundi(work.size.x / 1.5), 3)
	var rows: Array[PackedVector3Array] = []
	var lean: float = by.rng.randf_range(-0.25, 0.25)
	for row: int in 4:
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in columns + 1:
			var at: Vector2 = Vector2(float(column) / columns, row / 3.0)
			var sunk: float = sin(PI * clampf(at.x + lean * at.x * (1.0 - at.x), 0.0, 1.0))
			points.append(plane * Vector3(
				(at.x * 2.0 - 1.0) * half.x, SLATES - SAG * sunk * sin(PI * (0.25 + at.y * 0.6)),
				(at.y * 2.0 - 1.0) * half.y
			))
		rows.append(points)
	by.skin(rows, false, [], Vector2(by.rng.randf(), 0.0) * 1.5)
	var tint: Color = by.tint
	KitHamletSlates.gaps(work, plane, rows)
	_eave(work, plane, half, tint)
	_under(work, plane, Rect2(-half, half * 2.0))
	for index: int in _rafters(work):
		_rafter(work, plane, index, false)


## The lowest courses, slate by slate; some have slipped and some are gone.
## Then the two edges.
static func _eave(work: KitWork, plane: Transform3D, half: Vector2, tint: Color) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.SLATES)
	by.burn = work.burn * 0.3
	by.ash = DUST
	var x: float = -half.x
	while x < half.x - 0.05:
		var wide: float = minf(by.rng.randf_range(0.34, 0.6), half.x - x)
		if by.rng.randf() > 0.1:
			by.tint = tint * by.rng.randf_range(0.75, 1.0)
			by.box(
				plane * Vector3(
					x + wide * 0.5, SLATES * 0.5, half.y + by.rng.randf_range(-0.09, 0.0)
				),
				Vector3(wide * 0.96, SLATES * 0.8, 0.18), plane.basis, KitMesh.Cut.SHARP, true
			)
		x += wide
	by.tint = tint * 0.7
	for side: float in [-1.0, 1.0]:
		by.quad(
			plane * Vector3(side * half.x, SLATES, half.y * side),
			plane * Vector3(side * half.x, SLATES, -half.y * side),
			plane * Vector3(side * half.x, -0.02, -half.y * side),
			plane * Vector3(side * half.x, -0.02, half.y * side), Vector2(0.0, 0.1)
		)


## The boards and battens from below, `area` of the slope.
static func _under(work: KitWork, plane: Transform3D, area: Rect2) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.45, 0.42, 0.39)
	by.ash = 0.0
	var middle: Vector2 = area.get_center()
	by.box(
		plane * Vector3(middle.x, 0.012, middle.y), Vector3(area.size.x, 0.024, area.size.y),
		plane.basis
	)


static func _rafters(work: KitWork) -> int:
	return maxi(roundi(work.size.x / APART), 2) + 1


## One of the rafters; a bare one is solid by itself and may be broken off.
static func _rafter(work: KitWork, plane: Transform3D, index: int, is_bare: bool) -> void:
	var count: int = _rafters(work) - 1
	var x: float = (float(index) / count - 0.5) * (work.size.x - 0.5)
	var half: float = _long(work) * 0.5
	var top: float = -half
	if is_bare and work.rng.randf() < 0.25:
		top = lerpf(-half, half, work.rng.randf_range(0.2, 0.6))
	work.beam(
		plane * Vector3(x, -RAFTERS * 0.5, half - 0.12), plane * Vector3(x, -RAFTERS * 0.5, top),
		0.1, RAFTERS, Vector3.RIGHT, Vector2(-1.0, 1.0 if top > -half else -1.0), is_bare
	)


## Whole at one end, then strip by strip less of it, and at last nothing but
## rafters and a few battens. Toward +x, or for the later four varieties
## toward -x.
static func _torn(work: KitWork, is_stone: bool) -> void:
	var plane: Transform3D = _plane(work)
	var long: float = _long(work)
	var half: Vector2 = Vector2(work.size.x, long) * 0.5
	var way: float = 1.0 if work.shape < KitWork.SHAPES / 2 else -1.0
	var strips: int = maxi(roundi(work.size.x / STRIP), 4)
	var each: float = work.size.x / strips
	var whole: int = maxi(roundi(strips * work.rng.randf_range(WHOLE.x, WHOLE.y)), 1)
	var parts: Array[Rect2] = [Rect2(-half.x, -half.y, whole * each, long)]
	var left: float = work.rng.randf_range(0.75, 0.95)
	for strip: int in range(whole, strips):
		if left > 0.12:
			# What is left hangs at the eaves, or now and then from the ridge.
			parts.append(Rect2(-half.x + strip * each, half.y - left * long, each, left * long))
		left -= work.rng.randf_range(0.02, 0.36)
	var tint: Color = _tint(work, is_stone)
	for part: Rect2 in parts:
		var here: Rect2 = part
		if way < 0.0:
			here.position.x = -part.end.x
		_sheet(work, plane, here, tint)
	for index: int in _rafters(work):
		_rafter(work, plane, index, true)
	for batten: int in BATTENS:
		var z: float = lerpf(-half.y, half.y, (batten + work.rng.randf_range(0.2, 0.8)) / BATTENS)
		var from: float = lerpf(-half.x, half.x, work.rng.randf_range(0.3, 0.55)) * way
		var to: float = lerpf(-half.x, half.x, work.rng.randf_range(0.6, 0.98)) * way
		work.beam(
			plane * Vector3(from, 0.03, z), plane * Vector3(to, 0.03, z), 0.05, 0.04,
			plane.basis.z, Vector2(-1.0, 0.9)
		)
	work.plain(
		plane * Vector3(way * half.x * 0.5, 0.0, half.y), plane * Vector3(
			way * half.x * 0.5, 0.0, -half.y
		), 0.16, KitWork.WOOD
	)
	work.plain(
		plane * Vector3(way * (half.x - 0.3), 0.0, half.y), plane * Vector3(
			way * (half.x - 0.3), 0.0, -half.y
		), 0.16, KitWork.WOOD
	)


## A piece of what is left: slates above, battens below, and loose ones along
## its upper edge.
static func _sheet(work: KitWork, plane: Transform3D, part: Rect2, tint: Color) -> void:
	var middle: Vector2 = part.get_center()
	work.solid(
		plane * Vector3(middle.x, (SLATES - 0.02) * 0.5, middle.y),
		Vector3(part.size.x, SLATES + 0.02, part.size.y), KitWork.STONE, plane.basis
	)
	work.plains.append(work.solids[-1])
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.SLATES)
	by.tint = tint
	by.ash = DUST
	by.burn = work.burn * 0.3
	by.box(
		plane * Vector3(middle.x, SLATES * 0.5, middle.y),
		Vector3(part.size.x, SLATES, part.size.y), plane.basis
	)
	var x: float = part.position.x
	while x < part.end.x - 0.1:
		var wide: float = minf(by.rng.randf_range(0.24, 0.42), part.end.x - x)
		if by.rng.randf() < 0.75:
			by.tint = tint * by.rng.randf_range(0.7, 1.0)
			by.box(
				plane * Vector3(
					x + wide * 0.5, SLATES * 0.6, part.position.y + by.rng.randf_range(-0.08, 0.1)
				),
				Vector3(wide * 0.94, 0.03, 0.34),
				plane.basis * Basis(Vector3.UP, by.rng.randf_range(-0.12, 0.12)),
				KitMesh.Cut.SHARP, true
			)
		x += wide
	_under(work, plane, part)
