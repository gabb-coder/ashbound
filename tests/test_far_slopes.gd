extends SceneryCase
## From afar a place on a hillside is what it is on the level (test_far_outline):
## what stands lower than its middle is neither black nor left out.

const SETTINGS: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
const SideViews: GDScript = preload("res://tests/support/side_view.gd")
## Chunks of the story's road with walls and hedges put down by hand, twelve
## and more in each, all up and down a slope.
const OF_THE_ROAD: Array[Vector2i] = [Vector2i(-5, -7), Vector2i(-4, -6), Vector2i(-8, -8)]
## The places that chance has put near by, and on ground that falls by at least
## so much from the highest of its pieces to the lowest, m.
const LOWEST: Vector2i = Vector2i(-9, -9)
const HIGHEST: Vector2i = Vector2i(9, 9)
const FALLS: float = 2.0
const LEAST_SITES: int = 20
## It covers at least so much of what all of its boxes do, and so much where it is
## a few shapes: the houses of a hamlet that stand one over the other hide less of
## each other than on the level.
const LEAST_COVERED: float = 0.8
const LEAST_VERY_FAR: float = 0.75
## A colour that is the mean of others is no darker than the darkest of them.
const ROUNDED: float = 0.99
## No place reaches so far down, m.
const LIFT: float = 20.0

## What a PlaceFinder hands over: pieces and frame.
var _taken: Array[Array] = []


func test_the_walls_along_the_road_are_all_to_be_seen() -> void:
	var plan: SceneryPlan = plan_of(STORY_SEED)
	var finder: PlaceFinder = PlaceFinder.new(
		SETTINGS, false, Callable(), _take, func(_key: Vector3i) -> bool: return false
	)
	for coord: Vector2i in OF_THE_ROAD:
		finder._take_fixed(plan.cell(coord).pieces, false)
		var pieces: Array[SceneryPiece] = _taken[-1][0]
		assert_gt(_fall_of(pieces), FALLS, str(coord))
		_look_at("the road in %s" % coord, pieces, _taken[-1][1])


func test_a_place_that_was_let_down_onto_a_slope_is_all_there() -> void:
	var plan: SceneryPlan = plan_of(STORY_SEED)
	var count: int = 0
	for coord: Vector2i in coords(LOWEST, HIGHEST):
		for site: ScenerySite in plan.cell(coord).sites:
			if SceneryRecipes.SMALL_KINDS.has(site.kind):
				continue
			var pieces: Array[SceneryPiece] = site.pieces()
			if _fall_of(pieces) < FALLS:
				continue
			count += 1
			_look_at(
				"%s in %s" % [site.kind, coord], pieces, site.at,
				SceneryRecipes.far_share(site.kind)
			)
	assert_gt(count, LEAST_SITES)


func _take(pieces: Array[SceneryPiece], at: Transform3D, _small: bool, _share: float) -> void:
	_taken.append([pieces, at])


func _look_at(
	what: String, pieces: Array[SceneryPiece], frame: Transform3D, share: float = 1.0
) -> void:
	var whole: FarJoin = _joined(pieces, 1.0e6, 0.0)
	var seen: FarJoin = _joined(
		pieces, SETTINGS.far_triangles * share, SETTINGS.coarse_triangles * share
	)
	var plain: Array = seen.surface(Basis.IDENTITY)
	var coarse: Array = seen.coarse_surface(plain)
	var all: RefCounted = _side_of(whole.surface(Basis.IDENTITY), frame)
	var covered: Vector2 = Vector2(
		all.held_against(_side_of(plain, frame)).y, all.held_against(_side_of(coarse, frame)).y
	)
	var darkest: float = _darkest(whole.surface(Basis.IDENTITY)) * ROUNDED
	gut.p("%s falls %.1f m: %.2f covered, %.2f very far off" % [
		what, _fall_of(pieces), covered.x, covered.y,
	])
	assert_gte(_darkest(plain), darkest, "%s: its colour" % what)
	assert_gte(_darkest(coarse), darkest, "%s: its colour very far off" % what)
	assert_gte(covered.x, LEAST_COVERED, "%s: its outline" % what)
	assert_gte(covered.y, LEAST_VERY_FAR, "%s: its outline very far off" % what)


func _joined(pieces: Array[SceneryPiece], most: float, coarse: float) -> FarJoin:
	var join: FarJoin = FarJoin.new(pieces, roundi(most), roundi(coarse))
	while not join.step():
		pass
	return join


## What of `surface`, given in `frame`, stands out of the ground, and that far
## lifted that nothing of it is below 0, where a SideView sees nothing.
func _side_of(surface: Array, frame: Transform3D) -> RefCounted:
	var ground: TerrainGenerator = plan_of(STORY_SEED).ground
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX].duplicate()
	for index: int in points.size():
		var there: Vector3 = frame * points[index]
		points[index].y = LIFT + maxf(
			points[index].y, ground.ground_height(there.x, there.z) - frame.origin.y
		)
	var out: Array = surface.duplicate()
	out[Mesh.ARRAY_VERTEX] = points
	return SideViews.new([out] as Array[Array])


static func _darkest(surface: Array) -> float:
	var least: float = INF
	for color: Color in surface[Mesh.ARRAY_COLOR] as PackedColorArray:
		least = minf(least, color.r + color.g + color.b)
	return least


## From the highest of what stands on the ground to the lowest, m.
static func _fall_of(pieces: Array[SceneryPiece]) -> float:
	var low: float = INF
	var high: float = -INF
	for piece: SceneryPiece in pieces:
		if not SceneryKit.is_raised(piece.module):
			low = minf(low, piece.at.origin.y)
			high = maxf(high, piece.at.origin.y)
	return high - low
