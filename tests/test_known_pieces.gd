extends SceneryCase
## The pieces of a place are worked out once for all who want them. Whoever has
## had them leaves them as they were: a chunk planned once more, or by another
## peer in another order, has the same solids.

const OF_SEED: int = 77
## Chunks of open land that have some places in them.
const PLACES_LOW: Vector2i = Vector2i(2, -14)
const PLACES_HIGH: Vector2i = Vector2i(10, -4)


func test_a_chunk_planned_again_is_the_same() -> void:
	var asked: Array[Vector2i] = coords(PLACES_LOW, PLACES_HIGH)
	var plan: SceneryPlan = new_plan(OF_SEED)
	var once: int = plan.digest(asked)
	var places: int = 0
	for coord: Vector2i in asked:
		places += plan.cell(coord).sites.size()
	assert_gt(places, 1, "places in them")
	plan._cells.clear()
	plan._older.clear()
	assert_eq(plan.digest(asked), once, "from what is remembered")
	var other: SceneryPlan = new_plan(OF_SEED)
	var backwards: Array[Vector2i] = asked.duplicate()
	backwards.reverse()
	for coord: Vector2i in backwards:
		other.cell(coord)
	assert_eq(other.digest(asked), once, "the other way round")


func test_it_remembers_some_and_not_all() -> void:
	var known: KnownPieces = KnownPieces.new()
	var sites: Array[ScenerySite] = []
	for index: int in KnownPieces.REMEMBERED * 3:
		sites.append(ScenerySite.new())
	var first: SitePieces = known.of(sites[0])
	assert_same(known.of(sites[0]), first)
	for site: ScenerySite in sites:
		known.of(site)
	assert_lte(known._recent.size() + known._older.size(), KnownPieces.REMEMBERED * 2)
	assert_not_same(known.of(sites[0]), first, "long gone")
