class_name SceneryKit
extends RefCounted
## What scenery is built of: each module's shape, where it is solid and which
## materials it takes. The modules themselves are in the kit_*.gd files, one
## for each trade, each with its own list (MODULES) and `build`.
##
## A module stands on its own y 0 with its middle over its origin. A size of
## ONE asks for its usual one. Everything here is a pure function of the
## piece. Where it is solid is known without building any mesh, so that a
## server without a screen can ask.
##
## What was built is kept and handed out again, since the same wall stands in
## many places; so none of it may be changed, and all of it is for the main
## thread.

## What is kept of a module that has been built.
class Made:
	var solids: Array[ScenerySolid] = []
	## The boxes that stand for it from far off, what shows most first.
	var plains: Array[ScenerySolid] = []
	var bounds: AABB
	var tint: Color
	## Empty until somebody wants to see it.
	var arrays: Dictionary[StringName, Array] = {}
	var is_drawn: bool = false
	## What is drawn of it so far, while that is being done, and how many
	## parts of it.
	var work: KitWork
	var parts: int = 0


## A plain block of stone, made to measure, sharp and exact.
const BOX: StringName = &"box"
const STONE: SurfaceMaterial = KitWork.STONE
## So many are kept at least, and never more than twice as many.
const KEPT: int = 320
## Pieces that differ by less than this are the same piece, m and share.
const SIZE_STEP: float = 0.01
const LOOK_STEP: float = 0.125
## By less than this nobody sees far off that a piece is lower, m.
const LOWER: float = 0.25

static var _themes: Dictionary[StringName, GDScript] = {}
static var _sizes: Dictionary[StringName, Vector3] = {}
static var _raised: Dictionary[StringName, bool] = {}
## In how many parts a module is drawn that takes too long for one frame.
static var _parts: Dictionary[StringName, int] = {}
static var _made: Dictionary[Array, Made] = {}
## Those kept longer.
static var _older: Dictionary[Array, Made] = {}
## Those nobody asked for in all that time. Two go for each new one: to free
## hundreds of meshes at once takes milliseconds.
static var _leaving: Array[Made] = []


static func has(module: StringName) -> bool:
	_list()
	return _sizes.has(module)


static func modules() -> Array[StringName]:
	_list()
	return _sizes.keys()


## The size it has when none is asked for, m.
static func usual_size(module: StringName) -> Vector3:
	_list()
	return _sizes.get(module, Vector3.ONE)


## Whether it stands on or hangs from something else, and is solid wherever
## it is.
static func is_raised(module: StringName) -> bool:
	_list()
	return _raised.has(module)


## How far the piece reaches from its own origin across the ground, however it
## is turned about the upright, m.
static func radius(piece: SceneryPiece) -> float:
	var bounds: AABB = _shape(piece).bounds
	var out: float = 0.0
	for corner: int in 8:
		var at: Vector3 = piece.at.basis * bounds.get_endpoint(corner)
		out = maxf(out, Vector2(at.x, at.z).length())
	return out


## Where it is solid, in the frame `piece.at` is in. Builds no mesh.
static func solids(piece: SceneryPiece) -> Array[ScenerySolid]:
	var stood: Array[ScenerySolid] = []
	for solid: ScenerySolid in _shape(piece).solids:
		stood.append(solid.moved(piece.at))
	return stood


## What it looks like: for each material (SceneryMaterials) the arrays of one
## surface, in the piece's own frame, by the vertex contract of
## scenery_surface.gdshader. Not to be changed by whoever is given them.
static func arrays(piece: SceneryPiece) -> Dictionary[StringName, Array]:
	while not draw_part(piece):
		pass
	return _shape(piece).arrays


static func is_drawn(piece: SceneryPiece) -> bool:
	return _shape(piece).is_drawn


## Does a part of the work that arrays() of `piece` needs. Returns whether
## that was the last: from then on it answers at once.
static func draw_part(piece: SceneryPiece) -> bool:
	var made: Made = _shape(piece)
	if made.is_drawn:
		return true
	if made.work == null:
		made.work = _begin(piece, true)
	_build_part(made.work, made.parts)
	made.parts += 1
	made.is_drawn = made.parts >= _parts.get(piece.module, 1)
	if made.is_drawn:
		made.arrays = made.work.arrays()
		made.work = null
	return made.is_drawn


## The boxes that stand for it from far off and cast its shadow, in the frame
## `piece.at` is in, what shows most first. Builds no mesh.
static func plains(piece: SceneryPiece) -> Array[ScenerySolid]:
	var stood: Array[ScenerySolid] = []
	for plain: ScenerySolid in _shape(piece).plains:
		stood.append(plain.moved(piece.at))
	return stood


## About how much of the sky a box covers, m2.
static func shows(solid: ScenerySolid) -> float:
	return solid.half.y * maxf(solid.half.x, solid.half.z) + 0.3 * solid.half.x * solid.half.z


## What it looks like from far off: the arrays of one surface with a few
## triangles, drawn with FarLook.material() whatever it is made of (the vertex
## colours carry the difference).
static func far_arrays(piece: SceneryPiece) -> Array:
	return FarLook.arrays(piece, _shape(piece).plains)


## All its boxes that cover no less of the sky than `least`, m2, there, and the
## highest of the others if it would be lower without.
static func far_boxes(piece: SceneryPiece, least: float) -> Array[ScenerySolid]:
	var boxes: Array[ScenerySolid] = []
	var plains: Array[ScenerySolid] = _shape(piece).plains
	for solid: ScenerySolid in plains:
		if shows(solid) < least:
			break
		boxes.append(solid.moved(piece.at))
	var count: int = boxes.size()
	if count == 0 or count == plains.size():
		return boxes
	var top: float = -INF
	for index: int in count:
		top = maxf(top, plains[index].top())
	var highest: ScenerySolid = null
	for index: int in range(count, plains.size()):
		var end: float = plains[index].top()
		if end > top + LOWER:
			highest = plains[index]
			top = end
	if highest != null:
		boxes.append(highest.moved(piece.at))
	return boxes


static func far_tint(piece: SceneryPiece, surface: SurfaceMaterial) -> Color:
	return FarLook.tint(piece, surface, _shape(piece).tint)


## Lets go of all that was built.
static func forget() -> void:
	_made.clear()
	_older.clear()
	_leaving.clear()


static func _shape(piece: SceneryPiece) -> Made:
	var key: Array = _key(piece)
	if _made.has(key):
		return _made[key]
	var kept: Made = _older.get(key)
	for one: int in 2:
		_leaving.pop_back()
	if _made.size() >= KEPT:
		_leaving = _older.values()
		_older = _made
		_made = {}
	if kept != null:
		_made[key] = kept
		return kept
	var work: KitWork = _build(piece, false)
	var made: Made = Made.new()
	made.solids = work.solids
	made.bounds = work.bounds
	made.tint = work.stone_tint
	made.plains = work.plains if not work.plains.is_empty() else work.solids.duplicate()
	made.plains.sort_custom(
		func(a: ScenerySolid, b: ScenerySolid) -> bool: return shows(a) > shows(b)
	)
	_made[key] = made
	return made


static func _key(piece: SceneryPiece) -> Array:
	var size: Vector3 = piece.size.snappedf(SIZE_STEP)
	return [
		piece.module, size, posmod(piece.variety, KitWork.SHAPES * KitWork.STONE_TINTS.size()),
		snappedf(piece.burn, LOOK_STEP), snappedf(piece.ash, LOOK_STEP),
	]


static func _build(piece: SceneryPiece, drawn: bool) -> KitWork:
	var work: KitWork = _begin(piece, drawn)
	for part: int in _parts.get(piece.module, 1) if drawn else 1:
		_build_part(work, part)
	return work


static func _begin(piece: SceneryPiece, drawn: bool) -> KitWork:
	_list()
	var key: Array = _key(piece)
	var size: Vector3 = key[1]
	if piece.size == Vector3.ONE and piece.module != BOX:
		size = _sizes.get(piece.module, size)
	var exact: SceneryPiece = SceneryPiece.make(
		piece.module, Transform3D.IDENTITY, size, key[2], key[3], key[4]
	)
	return KitWork.new(exact, drawn, _raised.has(piece.module))


static func _build_part(work: KitWork, part: int) -> void:
	work.begin_part(part)
	if work.module == BOX:
		_box(work)
	elif _themes.has(work.module):
		_themes[work.module].call(&"build", work, work.module)
	else:
		push_warning("The kit has no module '%s'" % work.module)


static func _box(work: KitWork) -> void:
	work.solid(Vector3.UP * work.size.y * 0.5, work.size, STONE)
	if work.is_drawn:
		var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
		by.tint = work.stone_tint
		by.box(Vector3.UP * work.size.y * 0.5, work.size, Basis.IDENTITY, KitMesh.Cut.SHARP, true)


static func _list() -> void:
	if not _sizes.is_empty():
		return
	_sizes[BOX] = Vector3.ONE
	_raised[BOX] = true
	var themes: Array[GDScript] = [
		KitMasonry, KitDressings, KitGables, KitFieldStone, KitRubble, KitStock, KitPaving,
		KitTimber, KitJoinery, KitFences, KitRoof, KitCladding, KitKiln, KitLifting, KitIron,
		KitPump, KitCarts, KitBarrels, KitStores, KitFarm, KitRicks, KitGround, KitPeat,
		KitSnags, KitDeadWood, KitRelics,
		KitWorksTowers, KitWorksArch, KitWorksFaces, KitWorksWalls, KitWorksFloor,
		KitWorksLitter, KitWorksPlant, KitWorksInside, KitWorksStock,
		KitFieldsGrowth, KitFieldsThings, KitFieldsGround,
		KitHamletWalls, KitHamletRoofs, KitHamletTops, KitHamletInside, KitHamletTowers,
		KitHamletYard,
		KitWorksTram, KitWorksVan, KitWorksStacks, KitWorksTimber, KitWorksShores, KitWorksRopeway,
		KitWorksCovered,
		KitWorksLoads, KitWorksGround, KitWorksHuts, KitWorksHoist,
		KitWorksTrades,
		KitLinesTowers, KitLinesPosts, KitLinesRopeway, KitLinesTram, KitLinesWagons,
		KitLinesViaduct, KitLinesFallen,
		KitHamletStump,
	]
	for theme: GDScript in themes:
		var says: Dictionary = theme.get_script_constant_map()
		for module: StringName in says[&"MODULES"]:
			_sizes[module] = says[&"MODULES"][module]
			_themes[module] = theme
		for module: StringName in says.get(&"RAISED", []):
			_raised[module] = true
		_parts.merge(says.get(&"PARTS", {}))
