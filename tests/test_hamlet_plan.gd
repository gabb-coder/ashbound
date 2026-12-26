extends SceneryCase
## People lived all over this land: hamlets far enough apart to be a walk,
## houses often, small buildings in most chunks, and from nearly anywhere
## something they built is in sight.

const REACH: float = 1400.0
## A hamlet has about half a square kilometre to itself.
const HAMLETS: Vector2 = Vector2(1.2, 3.0)
const LEAST_HOUSES: float = 7.0
## What people built, and what they did not.
const NOT_BUILT: Array[StringName] = [
	&"tor", &"dead_giant", &"cairn", &"peat_cutting", &"charcoal_clamp", &"supply_drop",
	&"cart_wreck", &"field_gate", &"fallen_trunk", &"boulder_trio", &"wall_end", &"cart_wheel",
	&"stump_group",
]
const BY_QUARRY: float = 280.0
const FREE_SEEDS: Array[int] = [1, 77, 4242]
const SPOTS: int = 40
const LOOK: float = 400.0
const EYE: float = 1.65
## 25 pixels of 720 with the game's lens: so high at one metre off, m.
const READABLE: float = 0.0533
const PER_SQUARE_KM: float = 1000000.0


func test_there_are_hamlets_and_houses_all_over() -> void:
	for of_seed: int in FREE_SEEDS:
		var hamlets: int = 0
		var houses: int = 0
		for site: ScenerySite in plan_of(of_seed).sites_within(Vector2.ZERO, REACH):
			hamlets += int(site.kind == &"hamlet")
			houses += int(site.kind == &"house" or site.kind == &"farmstead")
		var area: float = PI * REACH * REACH / PER_SQUARE_KM
		assert_between(hamlets / area, HAMLETS.x, HAMLETS.y, "hamlets of world %d" % of_seed)
		assert_gt(houses / area, LEAST_HOUSES, "houses of world %d" % of_seed)


## Engines pumped and hauled for quarries: most stand in sight of one.
func test_an_engine_house_stands_by_a_quarry() -> void:
	var near: int = 0
	var all: int = 0
	for of_seed: int in FREE_SEEDS:
		var sites: Array[ScenerySite] = plan_of(of_seed).sites_within(Vector2.ZERO, REACH)
		for engine: ScenerySite in sites:
			if engine.kind != &"engine_house":
				continue
			all += 1
			near += int(sites.any(func(site: ScenerySite) -> bool:
				var away: float = site.at.origin.distance_to(engine.at.origin)
				return site.kind == &"quarry" and away < BY_QUARRY))
	assert_gt(near, all * 0.75, "%d of %d" % [near, all])


## The story's valley has its own places; chance puts no whole hamlet there.
func test_the_story_has_no_hamlets_by_chance() -> void:
	for kind: StringName in [&"hamlet", &"mill", &"engine_house", &"hall"]:
		assert_does_not_have(rules.story_kind_order, kind)
		assert_has(rules.kind_order, kind)


func test_an_outbuilding_keeps_to_its_chunk_and_clear_of_others() -> void:
	for of_seed: int in FREE_SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var found: int = 0
		var chunks: Array[Vector2i] = coords(Vector2i(-6, -7), Vector2i(4, 1))
		for coord: Vector2i in chunks:
			var sites: Array[ScenerySite] = plan.cell(coord).sites
			for site: ScenerySite in sites:
				if not rules.outbuildings.has(site.kind):
					continue
				found += 1
				var at: Vector2 = Vector2(site.at.origin.x, site.at.origin.z)
				assert_true(SceneryPlan.chunk_area(coord).grow(0.001 - site.radius).has_point(at))
				assert_lte(
					SceneryTract.relief_round(plan.ground, site.at.origin, site.radius),
					SceneryOutbuilding.relief_for(site.kind, rules) + 0.01
				)
				for other: ScenerySite in sites:
					if other != site:
						var gap: float = other.at.origin.distance_to(site.at.origin)
						assert_gt(gap, site.radius + other.radius - 0.01, "%v" % coord)
		assert_gt(found, chunks.size() / 5, "world %d" % of_seed)


func test_outbuildings_are_the_same_whoever_asks_first() -> void:
	var coord: Vector2i = Vector2i(5, -9)
	var alone: Array[ScenerySite] = new_plan(77).cell(coord).sites
	var shared: Array[ScenerySite] = plan_of(77).cell(coord).sites
	assert_eq(alone.size(), shared.size())
	for index: int in alone.size():
		assert_eq(alone[index].kind, shared[index].kind)
		assert_eq(alone[index].at, shared[index].at)


## From nine open spots of ten something people built is to be made out in at
## least two of the four directions, over the ground between.
func test_from_nearly_anywhere_there_is_something_to_see() -> void:
	var good: int = 0
	var seen: int = 0
	for of_seed: int in FREE_SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var draw: RandomNumberGenerator = RandomNumberGenerator.new()
		draw.seed = of_seed
		var spots: int = 0
		while spots < SPOTS / FREE_SEEDS.size():
			var at: Vector2 = Vector2(
				draw.randf_range(-600.0, 400.0), draw.randf_range(-800.0, 200.0)
			)
			if plan.ground.settings.pad.grow(20.0).has_point(at):
				continue
			spots += 1
			seen += 1
			good += int(_directions(plan, at) >= 2)
	assert_gte(float(good) / seen, 0.9)


func _directions(plan: SceneryPlan, at: Vector2) -> int:
	var eye: float = plan.ground.ground_height(at.x, at.y) + EYE
	var ways: Dictionary[int, bool] = {}
	var home: Vector2i = TerrainSettings.chunk_at(at.x, at.y)
	var reach: int = ceili(LOOK / CHUNK)
	for x: int in range(-reach, reach + 1):
		for z: int in range(-reach, reach + 1):
			for site: ScenerySite in plan.cell(home + Vector2i(x, z)).sites:
				var to: Vector2 = Vector2(site.at.origin.x, site.at.origin.z)
				var away: float = maxf(at.distance_to(to), site.radius)
				if away > LOOK or NOT_BUILT.has(site.kind):
					continue
				var skyline: float = _skyline(plan, at, to, away - site.radius * 0.5, eye)
				var top: float = (site.at.origin.y + _height(site) - eye) / away
				if top - maxf(skyline, (site.at.origin.y - eye) / away) >= READABLE:
					ways[posmod(roundi((to - at).angle() / (PI * 0.5)), 4)] = true
	return ways.size()


## How steeply one looks up over the ground on the way, as a slope.
func _skyline(plan: SceneryPlan, from: Vector2, to: Vector2, until: float, eye: float) -> float:
	var highest: float = -INF
	var off: float = 6.0
	while off < until:
		var at: Vector2 = from.move_toward(to, off)
		highest = maxf(highest, (plan.ground.height_at(at.x, at.y) - eye) / off)
		off += 6.0
	return highest


func _height(site: ScenerySite) -> float:
	var top: float = 0.0
	for piece: SceneryPiece in SceneryRecipes.make(site.kind, site.from_seed):
		for solid: ScenerySolid in SceneryKit.solids(piece):
			top = maxf(top, (solid.at * AABB(-solid.half, solid.half * 2.0)).end.y)
	return top
