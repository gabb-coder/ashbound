class_name FarLook
extends RefCounted
## What colour a piece of the kit has once it is a few plain boxes, so that a
## place does not change its colour where one mesh gives way to the other.
## Nothing here is chosen by hand: it is the mean of what the full module is
## drawn with, so that a new one, or a new photo, comes out right by itself.
##
## All of it is drawn with one material of its own (SceneryMaterials.FAR). That
## shows the masonry's photo with twice the light: a corner's colour ends at 1,
## and sawn stone or cloth is paler than the photographed wall. What a mason laid
## of cut stone says how high its courses are and gets its joints from the shader.

const RANGE: float = 2.0
## Of how many boxes, at most, a piece is from far off; and none of them
## covers less of the sky than this, m2.
const MOST: int = 6
const LEAST: float = 0.05
## But a slight place, of a few boxes, would hardly be there without the smaller
## ones: those too, down to this, m2.
const LEAST_OF_A_FEW: float = 0.01
## The masonry's photo is of stones in mortar. Any other surface shows so much
## of it, m, on each face that from afar only its mean is left.
const SMOOTH: Rect2 = Rect2(0.0, 0.0, 150.0, 150.0)
## A wall is one if it has at least so much of them for each part of sawn
## stone: its corners and coping are that.
const LEAST_MASONRY: float = 0.35
## How high a course of cut stone is, m, by what it is drawn with: the works
## yard's great stones, and what was dressed for any other wall.
const COURSES: Dictionary[StringName, float] = {
	SceneryMaterials.ASHLAR: 1.1, SceneryMaterials.DRESSED: KitLinesViaduct.COURSE,
}
## A box is laid in courses if it is at least so many of them high: anything
## lower is one stone or a few.
const LEAST_COURSES: float = 2.2
## The materials that stand for what a box is made of. Where a module has none
## of them (the iron of a cart is drawn on its wood) all of it counts.
const DRAWN_WITH: Dictionary[StringName, Array] = {
	&"stone": [
		SceneryMaterials.MASONRY, SceneryMaterials.DRESSED, SceneryMaterials.ASHLAR,
		SceneryMaterials.CLOTH, SceneryMaterials.ROCK, SceneryMaterials.SLATES,
	],
	&"wood": [SceneryMaterials.TIMBER, SceneryMaterials.BARK],
	&"metal": [SceneryMaterials.IRON],
}
## Not of the stone a place is built of, whatever that is.
const FROM_ELSEWHERE: Array[StringName] = [SceneryMaterials.SLATES, SceneryMaterials.CLOTH]

## For each module and each of its materials how much there is of it, by how
## readily it burns: the sum of its colours, w the area.
static var _seen: Dictionary[StringName, Dictionary] = {}
## For each of the same how much ash lies on what faces up: x the sum, y the area.
static var _ashes: Dictionary[StringName, Dictionary] = {}
static var _is_masonry: Dictionary[Array, bool] = {}
static var _courses: Dictionary[Array, float] = {}
static var _ash_shares: Dictionary[Array, float] = {}
## The tints worked out so far.
static var _tints: Dictionary[Array, Color] = {}


static func has_looked_at(module: StringName) -> bool:
	return _seen.has(module)


## Builds `module` once, burnt through, to see where and how much it takes
## that. Whoever wants its colour and finds that nobody has does it then; for
## the others it is done when there is nothing better to do.
static func look_at(module: StringName) -> void:
	var of: Dictionary[StringName, Array] = {}
	var ashes: Dictionary[StringName, Vector2] = {}
	var full: Dictionary[StringName, Array] = SceneryKit.arrays(
		SceneryPiece.make(module, Transform3D.IDENTITY, Vector3.ONE, 0, 1.0)
	)
	for id: StringName in full:
		# Dead grass has no photo to take a mean of, and is not seen from afar.
		if id == SceneryMaterials.PLANTS:
			continue
		of[id] = FarMeasure.colors_of(full[id], FarMeasure.albedo_of(id))
		ashes[id] = FarMeasure.ash_on(full[id])
	_ashes[module] = ashes
	_seen[module] = of


## What everything far off is drawn with.
static func material() -> ShaderMaterial:
	return SceneryMaterials.of(SceneryMaterials.FAR)


## The boxes that stand for `piece`, those that show most first, as one
## surface in its own frame.
static func arrays(piece: SceneryPiece, plains: Array[ScenerySolid]) -> Array:
	var mesh: KitMesh = KitMesh.new(piece.variety)
	for solid: ScenerySolid in plains.slice(0, MOST):
		if SceneryKit.shows(solid) < LEAST:
			break
		add(mesh, piece, solid)
	return mesh.arrays()


## A box of `piece`, wherever it stands, as it is seen from far off.
static func add(mesh: KitMesh, piece: SceneryPiece, solid: ScenerySolid) -> void:
	mesh.ash = piece.ash * ash_share(piece.module, solid.surface)
	var course: float = 0.0
	var window: Rect2 = Rect2()
	if not is_masonry(piece.module, solid.surface):
		course = course_of(piece.module, solid)
		window = SMOOTH if course == 0.0 else Rect2()
	mesh.tint = SceneryKit.far_tint(piece, solid.surface)
	# What tells the shader near by how smooth a corner is worn (UV2.y).
	mesh.gloss = course
	shape(mesh, solid, solid.half, window)
	mesh.gloss = 0.0


## How many triangles shape() makes of `solid`.
static func triangles_of(solid: ScenerySolid) -> int:
	return KitMesh.TRIANGLES_OF_A_HEAP if solid.narrows > 0.0 else KitMesh.TRIANGLES_OF_A_BOX


## `solid` with `half` for its size, whatever its colour.
static func shape(
	mesh: KitMesh, solid: ScenerySolid, half: Vector3, window: Rect2 = Rect2()
) -> void:
	var at: Transform3D = solid.at
	if solid.narrows > 0.0:
		mesh.heap(at.origin, half * 2.0, at.basis, solid.narrows, window)
	else:
		mesh.box(at.origin, half * 2.0, at.basis, KitMesh.Cut.SHARP, false, window)


## The colour for the corners of a box of `piece` that is made of `surface`,
## its soot and all. `stone`: the tint of the stone the piece is of.
static func tint(piece: SceneryPiece, surface: SurfaceMaterial, stone: Color) -> Color:
	var burn: float = snappedf(piece.burn, SceneryKit.LOOK_STEP)
	var key: Array = [piece.module, surface.id, stone, burn]
	if not _tints.has(key):
		_tints[key] = _work_out(piece.module, surface, stone, burn)
	return _tints[key]


static func _work_out(
	module: StringName, surface: SurfaceMaterial, stone: Color, burn: float
) -> Color:
	var sum: Vector4 = Vector4.ZERO
	var of: Dictionary = _drawn_with(module, surface)
	for id: StringName in of:
		for index: int in FarMeasure.BURNS:
			sum += FarMeasure.burnt(of[id][index], burn * (index + 0.5) / FarMeasure.BURNS)
	if sum.w == 0.0:
		return stone / RANGE
	var seen: Vector3 = Vector3(sum.x, sum.y, sum.z) / sum.w
	var is_local: bool = not FROM_ELSEWHERE.any(func(id: StringName) -> bool: return of.has(id))
	if surface == KitWork.STONE and is_local:
		var usual: Color = KitWork.STONE_TINTS[0]
		seen *= Vector3(stone.r / usual.r, stone.g / usual.g, stone.b / usual.b)
	seen = (seen / (FarMeasure.albedo_of(SceneryMaterials.MASONRY) * RANGE)).min(Vector3.ONE)
	return Color(seen.x, seen.y, seen.z)


## Whether a box of it stands for stones in mortar.
static func is_masonry(module: StringName, surface: SurfaceMaterial) -> bool:
	var key: Array = [module, surface.id]
	if not _is_masonry.has(key):
		_is_masonry[key] = _weigh(module, surface)
	return _is_masonry[key]


static func _weigh(module: StringName, surface: SurfaceMaterial) -> bool:
	var of: Dictionary = _drawn_with(module, surface)
	var stones: float = 0.0
	var others: float = 0.0
	for id: StringName in of:
		for index: int in FarMeasure.BURNS:
			if id == SceneryMaterials.MASONRY:
				stones += of[id][index].w
			else:
				others += of[id][index].w
	return stones > others * LEAST_MASONRY


## How high the courses are that `solid`, a box of `module` which is not
## masonry, is laid in, m; 0 if it is no such wall.
static func course_of(module: StringName, solid: ScenerySolid) -> float:
	if solid.surface != KitWork.STONE or solid.narrows > 0.0:
		return 0.0
	var key: Array = [module, solid.surface.id]
	if not _courses.has(key):
		_courses[key] = _weigh_courses(module, solid.surface)
	return _courses[key] if solid.half.y * 2.0 >= _courses[key] * LEAST_COURSES else 0.0


## Those of the cut stone that most of it is drawn with.
static func _weigh_courses(module: StringName, surface: SurfaceMaterial) -> float:
	var of: Dictionary = _drawn_with(module, surface)
	var most: float = 0.0
	var found: float = 0.0
	for id: StringName in of:
		var area: float = 0.0
		for index: int in FarMeasure.BURNS:
			area += of[id][index].w
		if area > most:
			most = area
			found = COURSES.get(id, 0.0)
	return found


## How much of the ash that a level thing holds lies on what of `module` a box
## made of `surface` stands for: hardly any on a steep roof.
static func ash_share(module: StringName, surface: SurfaceMaterial) -> float:
	var key: Array = [module, surface.id]
	if not _ash_shares.has(key):
		var sum: Vector2 = Vector2.ZERO
		for id: StringName in _drawn_with(module, surface):
			sum += _ashes[module][id]
		_ash_shares[key] = sum.x / sum.y if sum.y > 0.0 else 1.0
	return _ash_shares[key]


## Of the materials of `module`, those a box made of `surface` stands for.
static func _drawn_with(module: StringName, surface: SurfaceMaterial) -> Dictionary:
	if not _seen.has(module):
		look_at(module)
	var ids: Array = DRAWN_WITH.get(surface.id, [])
	var of: Dictionary = {}
	for id: StringName in _seen[module]:
		if ids.has(id):
			of[id] = _seen[module][id]
	return of if not of.is_empty() else _seen[module]
