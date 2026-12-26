extends SceneryCase
## The places of the open land: how many there are, which, how far apart and on
## what ground; and the walls that lead off from them.

const AREA_LOW: Vector2 = Vector2(-1500.0, -1500.0)
const AREA_SIDE: float = 3000.0
const REACH: float = 2150.0
## The share of the usual distance between two of a kind laid by hand.
const BY_HAND: float = 0.5


func _sites(of_seed: int) -> Array[ScenerySite]:
	var area: Rect2 = Rect2(AREA_LOW, Vector2.ONE * AREA_SIDE)
	return plan_of(of_seed).sites_within(Vector2.ZERO, REACH).filter(
		func(site: ScenerySite) -> bool: return area.has_point(_flat(site))
	)


func _flat(site: ScenerySite) -> Vector2:
	return Vector2(site.at.origin.x, site.at.origin.z)


func test_most_squares_have_a_place_and_all_kinds_come() -> void:
	for of_seed: int in SEEDS:
		var sites: Array[ScenerySite] = _sites(of_seed)
		var squares: float = pow(AREA_SIDE / (rules.square_chunks * CHUNK), 2.0)
		# The story's world has places laid by hand besides those chance gives it.
		var most: float = 1.05 if of_seed == STORY_SEED else 0.98
		assert_between(sites.size() / squares, 0.85, most, "world %d" % of_seed)
		var kinds: Dictionary[StringName, int] = {}
		for site: ScenerySite in sites:
			kinds[site.kind] = kinds.get(site.kind, 0) + 1
		for kind: StringName in SceneryRecipes.HILL_KINDS:
			if of_seed != STORY_SEED or rules.story_kind_order.has(kind):
				assert_gt(kinds.get(kind, 0), 0, "%s in world %d" % [kind, of_seed])


## Chance keeps two of a kind well apart. Two that were both laid by hand may
## stand half as far from each other: old Marrable is one parish, with a hamlet
## on either side of its road.
func test_the_same_kind_never_stands_near_itself() -> void:
	for of_seed: int in SEEDS:
		var sites: Array[ScenerySite] = _sites(of_seed)
		var by_hand: Array[ScenerySite] = plan_of(of_seed).laid_out.fixed_sites
		var near: Array[String] = []
		for index: int in sites.size():
			for other: int in index:
				var apart: float = _flat(sites[index]).distance_to(_flat(sites[other]))
				if sites[index].kind != sites[other].kind:
					if apart < sites[index].radius + sites[other].radius:
						near.append("%s in %s" % [sites[index].kind, sites[other].kind])
					continue
				var least: float = rules.rule_of(sites[index].kind).apart
				if by_hand.has(sites[index]) and by_hand.has(sites[other]):
					least *= BY_HAND
				if apart < least:
					near.append("%s: %.0f m" % [sites[index].kind, apart])
		assert_eq(near, [], "world %d" % of_seed)


func test_the_lists_of_kinds_name_all_the_rules_know() -> void:
	for order: Array[StringName] in [rules.kind_order, rules.story_kind_order]:
		for kind: StringName in order:
			assert_not_null(rules.rule_of(kind), kind)
	for rule: SceneryKindRule in rules.kinds:
		assert_has(rules.kind_order, rule.kind)


func test_each_place_stands_on_ground_it_can_stand_on() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		for site: ScenerySite in _sites(of_seed):
			var at: Vector2 = _flat(site)
			assert_almost_eq(site.at.origin.y, plan.ground.ground_height(at.x, at.y), 0.001)
			assert_true(SceneryPlan.chunk_area(site.coord).grow(0.001 - site.radius).has_point(at))
			var low: float = INF
			var high: float = -INF
			for step: int in 16:
				var round_it: Vector2 = at + Vector2.from_angle(step * TAU / 16) * site.radius
				var height: float = plan.ground.ground_height(round_it.x, round_it.y)
				low = minf(low, height)
				high = maxf(high, height)
			# A large place asks for less than a cairn does: its houses each stand level.
			var rule: SceneryKindRule = rules.rule_of(site.kind)
			var most: float = rules.any_relief
			if rule != null:
				most = maxf(most, rule.most_relief)
			assert_lt(high - low, most * 1.4, "%s at %v" % [site.kind, at])
			assert_has(plan.cell(site.coord).sites, site)


func test_sites_are_the_same_with_and_without_the_chunks() -> void:
	var plan: SceneryPlan = plan_of(77)
	var found: Array[ScenerySite] = plan.sites_within(Vector2(0.0, -400.0), 500.0)
	var square: Vector2i = plan.square_at(Vector2i(6, -8))
	assert_eq(plan.site_of(square), new_plan(77).site_of(square))
	var in_chunks: Array[ScenerySite] = []
	for coord: Vector2i in coords():
		for site: ScenerySite in plan.cell(coord).sites:
			if SceneryRecipes.HILL_KINDS.has(site.kind):
				if _flat(site).distance_to(Vector2(0.0, -400.0)) <= 500.0:
					in_chunks.append(site)
	assert_eq(found.size(), in_chunks.size())
	for site: ScenerySite in in_chunks:
		assert_has(found, site)


func test_the_yard_has_its_ring_of_places() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var stood: int = 0
		for box: Rect2 in plan.layout.ring_boxes:
			for site: ScenerySite in plan.sites_within(box.get_center(), box.size.length()):
				if box.grow(0.01).has_point(_flat(site)):
					stood += 1
					break
		assert_gte(stood, plan.layout.ring_boxes.size() - 1, "world %d" % of_seed)


func test_field_walls_lead_along_the_hillside() -> void:
	var plan: SceneryPlan = plan_of(77)
	var lengths: int = 0
	var gaps: int = 0
	for coord: Vector2i in coords():
		var tract: SceneryTract = plan.tract_of(plan.square_at(coord))
		for wall: SceneryFieldWall in tract.walls:
			for index: int in wall.figures.size():
				var from: Vector3 = wall.ends[index * 2]
				var to: Vector3 = wall.ends[index * 2 + 1]
				assert_between(from.distance_to(to), 1.75, 2.15, "a segment is 2 m long")
				if index > 0 and from.distance_to(wall.ends[index * 2 - 1]) > 0.01:
					gaps += 1
				lengths += 1
	assert_gt(lengths, 500)
	assert_gt(gaps, 20, "with openings in them")


func test_one_place_asked_for_first_is_where_it_would_have_been() -> void:
	# The square beside the yard, whose place keeps off the ring's.
	for of_seed: int in SEEDS:
		for square: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -2), Vector2i(-1, -2)]:
			assert_eq(
				new_plan(of_seed).site_of(square), plan_of(of_seed).site_of(square),
				"%v of world %d" % [square, of_seed]
			)
