class_name SceneryBlocks
extends RefCounted
## What is so far off that only its bulk is seen, as plain blocks: one for
## each thing that is solid, and further off one for each of the boxes that
## stand for the whole piece. By the hundred they are a single draw.
##
## An object of this works out those of some places, a few pieces at a time.

## The box round the largest block there may be, foot at the origin, m.
const LARGEST: AABB = AABB(Vector3(-12.0, 0.0, -12.0), Vector3(24.0, 16.0, 24.0))
const FIGURE: StringName = &"block"
const FURTHER: StringName = &"block_further"
const FIGURES: Array[StringName] = [FIGURE, FURTHER]
const ASH: float = 0.7
## The face of a FarmMesh box that lies on the ground.
const LOWER_FACE: int = 3
const PIECES_A_STEP: int = 4
## What is longer than this on the ground is a wall, m, and grows at both ends
## by so many times what others lose.
const WALL_FROM: float = 1.0
const OVERLAP: float = 1.2

## One instance (ScatterKit.FLOATS_EACH floats) for each block, canonical.
var floats: PackedFloat32Array = PackedFloat32Array()
## The same for further off: fewer, and none that nobody could make out there.
var further: PackedFloat32Array = PackedFloat32Array()

var _sites: Array[ScenerySite]
var _settings: SceneryViewSettings
var _most: int
var _making: SitePieces
var _next: int = 0
var _solids: Array[ScenerySolid] = []
var _bulk: Array[ScenerySolid] = []


## `most`: only so many of the highest of each place, or 0 for all that anybody
## can make out.
func _init(sites: Array[ScenerySite], settings: SceneryViewSettings, most: int = 0) -> void:
	_sites = sites.duplicate()
	_settings = settings
	_most = most


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if _sites.is_empty():
		return true
	if _making == null:
		_making = SitePieces.new(_sites.back())
	if not _making.is_done():
		_making.step()
		return false
	for piece: SceneryPiece in _making.pieces.slice(_next, _next + PIECES_A_STEP):
		if _most > 0:
			_solids.append_array(_seen(SceneryKit.plains(piece), _settings.skyline_least))
			continue
		_solids.append_array(_seen(SceneryKit.solids(piece), _settings.small_least))
		_bulk.append_array(_seen(_bulk_of(piece), _settings.small_least_further))
	_next += PIECES_A_STEP
	_keep_highest()
	if _next < _making.pieces.size():
		return false
	_finish_site(_sites.pop_back().at)
	return _sites.is_empty()


## A block 1 m along each side, its foot at the origin.
static func mesh() -> ArrayMesh:
	var by: FarmMesh = FarmMesh.new()
	by.ash = ASH
	by.box(Vector3.UP * 0.5, Vector3.ONE, Basis.IDENTITY, 0.0, [LOWER_FACE])
	return by.commit(null)


## The boxes that stand for a piece from far off (a window is one dark one). A
## rock is still the solids that make it round: its one box would be a crate.
static func _bulk_of(piece: SceneryPiece) -> Array[ScenerySolid]:
	var plains: Array[ScenerySolid] = SceneryKit.plains(piece)
	var is_round: Callable = func(solid: ScenerySolid) -> bool: return solid.narrows > 0.0
	return SceneryKit.solids(piece) if plains.any(is_round) else plains


## Those that cover at least `least` m2 of the sky.
static func _seen(some: Array[ScenerySolid], least: float) -> Array[ScenerySolid]:
	return some.filter(
		func(solid: ScenerySolid) -> bool: return SceneryKit.shows(solid) >= least
	)


## Drops all but the highest so far: a yard has hundreds, too many to put in
## order at once.
func _keep_highest() -> void:
	if _most == 0 or _solids.size() <= _most:
		return
	_solids.sort_custom(
		func(a: ScenerySolid, b: ScenerySolid) -> bool: return a.top() > b.top()
	)
	_solids.resize(_most)


func _finish_site(frame: Transform3D) -> void:
	# All of a place goes into the ground together, as deep as it is high.
	var high: float = maxf(
		ScenerySolid.height_of(_solids, 0.0), ScenerySolid.height_of(_bulk, 0.0)
	)
	for solid: ScenerySolid in _solids:
		floats.append_array(_instance(solid.moved(frame), high, _settings))
	for solid: ScenerySolid in _bulk:
		further.append_array(_instance(solid.moved(frame), high, _settings))
	_solids.clear()
	_bulk.clear()
	_making = null
	_next = 0


## `high`: how high the place is that it is a block of, m.
static func _instance(
	solid: ScenerySolid, high: float, settings: SceneryViewSettings
) -> PackedFloat32Array:
	# Only thinner than what it stands for, and as high: solids that lie one on
	# the other would let the sky through between them. And a wall is longer by
	# what the one it runs up against at a corner is thinner.
	var is_thin_x: bool = solid.half.x < solid.half.z
	var thin: Vector3 = Vector3.RIGHT if is_thin_x else Vector3.BACK
	var size: Vector3 = (solid.half * 2.0 - thin * settings.block_inset * 2.0).maxf(
		settings.block_inset
	)
	if maxf(solid.half.x, solid.half.z) * 2.0 > WALL_FROM:
		size += (Vector3.ONE - Vector3.UP - thin) * settings.block_inset * 2.0 * OVERLAP
	var along: Basis = solid.at.basis * Basis.from_scale(size)
	var foot: Vector3 = solid.at.origin - along.y * 0.5
	var tint: Color = settings.other_tint
	if solid.surface != null:
		tint = settings.block_tints.get(solid.surface.id, tint)
	return PackedFloat32Array([
		along.x.x, along.y.x, along.z.x, foot.x,
		along.x.y, along.y.y, along.z.y, foot.y,
		along.x.z, along.y.z, along.z.z, foot.z,
		tint.r, tint.g, tint.b, tint.a, 0.0, 0.0, 0.0, high,
	])
