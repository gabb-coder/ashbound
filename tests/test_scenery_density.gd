extends SceneryCase
## Whether the open land is full: what somebody has round him who stands
## anywhere at all in it, in every world. Whether he sees places whichever way
## he turns, over the land between. And whether places stand round the yard,
## where everybody sets out.

## Pieces of land looked at in each world, and spots in each piece.
const PIECES: int = 8
const SPOTS: int = 12
const PIECE_HALF: float = 60.0
## The middles of the pieces lie this near to the origin, m.
const LAND_HALF: float = 1000.0
## The aims: within so many metres anything at all, something upright, a
## place, a wall or a hut; and so many kinds of thing.
const ANYTHING: float = 6.0
const UPRIGHT: float = 60.0
const PLACE: float = 150.0
const KINDS: int = 3
## This share of the spots may miss each by a little: a sprinkling so even that
## none does would look like one.
const MISSED: float = 0.02
## The ring round the yard: its middle, how near and how far, m, and how many
## places.
const YARD: Vector2 = Vector2(0.0, -32.0)
const RING_FROM: float = 130.0
const RING_TO: float = 320.0
const RING_PLACES: int = 10
## The open worlds one is put down in, how often in each, and how far from the
## origin at most, x and z, m.
const OPEN_WORLDS: Array[int] = [77, 4242, STORY_SEED]
const LOOKS: int = 30
const LOOK_HALF: float = 2000.0
## From this share of the spots there is a place to be seen within 300 m in
## three of the four quarters round one, and from every one in two.
const THREE_QUARTERS: float = 0.88
## So many things at least stand on hillsides in a piece of land that large.
const SOME_CHUNKS: Vector2i = Vector2i(12, 12)
const ON_SLOPES: int = 2
## Of all quarters, no more than this share may have none in it that is large
## enough to tell what it is.
const EMPTY: float = 0.07


func test_wherever_one_stands_there_is_something_to_see() -> void:
	for of_seed: int in SEEDS:
		var density: SceneryDensity = SceneryDensity.new(plan_of(of_seed))
		var draw: RandomNumberGenerator = RandomNumberGenerator.new()
		draw.seed = of_seed
		var spots: int = 0
		var missed: Dictionary[StringName, int] = {}
		for piece: int in PIECES:
			var middle: Vector2 = _random(draw, LAND_HALF)
			for turn: int in SPOTS:
				var at: Vector2 = middle + _random(draw, PIECE_HALF)
				if density.may_be_filled(at):
					spots += 1
					_count_missed(density.round_about(at), missed)
		assert_gt(spots, PIECES * SPOTS / 2, "world %d" % of_seed)
		for what: StringName in missed:
			assert_lte(missed[what] / float(spots), MISSED, "%s, world %d" % [what, of_seed])


## Counting what stands there is not enough: half of it lies behind a rise.
func test_whichever_way_one_turns_there_is_a_place_to_be_seen() -> void:
	var spots: int = 0
	var in_three: int = 0
	var empty: int = 0
	for of_seed: int in OPEN_WORLDS:
		var plan: SceneryPlan = SceneryPlan.new(
			TerrainGenerator.new(TERRAIN, of_seed), rules, rules.layout_of(false, of_seed)
		)
		var sight: ScenerySight = ScenerySight.new(plan)
		for at: Vector2 in _open_spots(plan, LOOKS):
			sight.least_slope = ScenerySight.LEAST_SLOPE
			var quarters: int = sight.quarters_from(at)
			assert_gte(quarters, 2, "world %d at %v" % [of_seed, at])
			spots += 1
			in_three += int(quarters >= 3)
			sight.least_slope = ScenerySight.READABLE_SLOPE
			empty += ScenerySight.QUARTERS - sight.quarters_from(at)
	assert_gte(in_three / float(spots), THREE_QUARTERS)
	assert_lte(empty / float(spots * ScenerySight.QUARTERS), EMPTY)
	gut.p("%d of %d spots with three quarters, %d quarters empty" % [in_three, spots, empty])


func _open_spots(plan: SceneryPlan, count: int) -> PackedVector2Array:
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = plan.ground.ground_seed
	var found: PackedVector2Array = PackedVector2Array()
	while found.size() < count:
		var at: Vector2 = _random(draw, LOOK_HALF)
		if not plan.is_bare(TerrainSettings.chunk_at(at.x, at.y)):
			found.append(at)
	return found


## The slopes that face whoever looks out from below have something too.
func test_a_hillside_too_steep_for_a_house_is_not_bare() -> void:
	for of_seed: int in OPEN_WORLDS.slice(0, 2):
		var plan: SceneryPlan = plan_of(of_seed)
		var on_slopes: int = 0
		for coord: Vector2i in coords(LOW, LOW + SOME_CHUNKS):
			for site: ScenerySite in plan.cell(coord).sites:
				if rules.hillside_kinds.has(site.kind) and SceneryTract.relief_round(
					plan.ground, site.at.origin, site.radius
				) > rules.outbuilding_relief:
					on_slopes += 1
		assert_gte(on_slopes, ON_SLOPES, "world %d" % of_seed)


func test_the_storys_valley_has_no_house_nobody_left_there() -> void:
	for site: ScenerySite in _all_sites(plan_of(STORY_SEED)):
		if rules.outbuildings.has(site.kind) or rules.hillside_kinds.has(site.kind):
			assert_does_not_have(rules.not_in_story, site.kind, "at %v" % site.at.origin)


func _all_sites(plan: SceneryPlan) -> Array[ScenerySite]:
	var found: Array[ScenerySite] = []
	for coord: Vector2i in coords(LOW, LOW + SOME_CHUNKS):
		found.append_array(plan.cell(coord).sites)
	return found


func test_ten_places_stand_round_the_yard() -> void:
	for of_seed: int in SEEDS:
		var places: int = 0
		for site: ScenerySite in plan_of(of_seed).sites_within(YARD, RING_TO):
			if Vector2(site.at.origin.x, site.at.origin.z).distance_to(YARD) >= RING_FROM:
				places += 1
		assert_gte(places, RING_PLACES, "world %d" % of_seed)


func _count_missed(found: Dictionary[StringName, float], missed: Dictionary[StringName, int]) -> void:
	for what: StringName in found:
		var is_missed: bool = found[what] < KINDS
		if what != &"kinds":
			is_missed = found[what] > {
				&"nearest": ANYTHING, &"upright": UPRIGHT, &"place": PLACE,
			}[what]
		missed[what] = missed.get(what, 0) + (1 if is_missed else 0)


static func _random(draw: RandomNumberGenerator, half: float) -> Vector2:
	return Vector2(draw.randf_range(-half, half), draw.randf_range(-half, half))
