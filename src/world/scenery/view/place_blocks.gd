class_name PlaceBlocks
extends RefCounted
## The places of the open land as plain blocks (SceneryBlocks): the small ones
## from where they are no longer drawn in full, and on the skyline, beyond the
## plain meshes, the tallest things of the others.

const CHUNK: Vector2 = Vector2.ONE * TerrainSettings.CHUNK_SIZE

var _settings: SceneryViewSettings
var _in_browser: bool
var _plan: SceneryPlan
## Does a piece of the work of planning a chunk; returns whether it is done.
var _plan_chunk: Callable
## Blocks being worked out, by the land they are for.
var _making: Dictionary[Rect2, SceneryBlocks] = {}


func _init(settings: SceneryViewSettings, in_browser: bool, plan_chunk: Callable) -> void:
	_settings = settings
	_in_browser = in_browser
	_plan_chunk = plan_chunk


## Another world, or the first. The rings let go of the lists.
func start_over(plan: SceneryPlan) -> void:
	_plan = plan
	_making.clear()


## Hands `rings` what it draws by the hundred.
func add_to(rings: ScatterRings) -> void:
	var small: RoundTheEye = RoundTheEye.new(TerrainSettings.CHUNK_SIZE, _small_blocks)
	var near_to: float = _settings.near_reach(true, _in_browser) - _settings.small_overlap
	var further_from: float = maxf(_settings.small_further_from, near_to)
	_add(rings, small, SceneryBlocks.FIGURE, Vector2(near_to, further_from), 0.0)
	_add(
		rings, small, SceneryBlocks.FURTHER, Vector2(further_from, _settings.small_far_to),
		_settings.small_shrink
	)
	var chunks: int = _plan.rules.square_chunks if _plan.rules != null else 1
	var skyline: RoundTheEye = RoundTheEye.new(
		chunks * TerrainSettings.CHUNK_SIZE, _skyline_blocks.bind(chunks)
	)
	var between: Vector2 = Vector2(_settings.far_to, _settings.skyline_to)
	_add(rings, skyline, SceneryBlocks.FIGURE, between, _settings.skyline_shrink)


func _add(
	rings: ScatterRings, lists: RoundTheEye, figure: StringName, between: Vector2, shrink: float
) -> void:
	var ring: ScatterRing = ScatterRing.new(
		SceneryBlocks.mesh(), SceneryMaterials.of(SceneryMaterials.MASONRY), between, shrink,
		SceneryBlocks.LARGEST, false, false, _settings
	)
	ring.lists = lists
	ring.figures = [figure]
	rings.add_ring(ring)


func _small_blocks(coord: Vector2i) -> Variant:
	if not _plan_chunk.call(coord):
		return null
	var area: Rect2 = Rect2(Vector2(coord) * TerrainSettings.CHUNK_SIZE, CHUNK)
	var small: Callable = func() -> Array[ScenerySite]:
		return _plan.cell(coord).sites.filter(is_small)
	return _blocks_in(area, small, 0)


func _skyline_blocks(square: Vector2i, chunks: int) -> Variant:
	var area: Rect2 = Rect2(Vector2(square) * CHUNK * chunks, CHUNK * chunks)
	if not are_sites_known(_plan, area):
		return null
	var there: Callable = func() -> Array[ScenerySite]: return sites_in(_plan, area)
	return _blocks_in(area, there, _settings.skyline_blocks)


## Does a small piece of the work of finding the blocks of the places that
## `sites` tells for `area`. Returns them once they are all there, else null.
func _blocks_in(area: Rect2, sites: Callable, most: int) -> Variant:
	if not _making.has(area):
		_making[area] = SceneryBlocks.new(sites.call(), _settings, most)
	if not _making[area].step():
		return null
	var made: SceneryBlocks = _making[area]
	_making.erase(area)
	var tiles: Dictionary = {SceneryBlocks.FIGURE: ScatterTile.new(made.floats, area)}
	if not made.further.is_empty():
		tiles[SceneryBlocks.FURTHER] = ScatterTile.new(made.further, area)
	return tiles


static func is_small(site: ScenerySite) -> bool:
	return SceneryRecipes.SMALL_KINDS.has(site.kind)


## Does a small piece of the work of finding the places of `area`. Returns
## whether sites_in() has the answer without any.
static func are_sites_known(plan: SceneryPlan, area: Rect2) -> bool:
	return plan.plan_sites(area.get_center(), area.size.length() * 0.5)


## The places whose middle lies in `area`.
static func sites_in(plan: SceneryPlan, area: Rect2) -> Array[ScenerySite]:
	var middle: Vector2 = area.get_center()
	var reach: float = area.size.length() * 0.5
	return plan.sites_within(middle, reach).filter(func(site: ScenerySite) -> bool:
		return area.has_point(Vector2(site.at.origin.x, site.at.origin.z)))
