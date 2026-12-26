extends LinesCase
## What ropeways and tramways are made of: ropes that hang as ropes do, towers
## that hold them, viaducts nobody is out of reach on.

const LOOKS: int = 40


func test_a_rope_hangs_in_a_catenary() -> void:
	# The widest span there is, and a rope as slack as that makes it.
	var across: float = 76.0
	var sag: float = HangingRope.sag_over(across, rules.lines.sag_of_100)
	var rope: HangingRope = HangingRope.make(Vector3.ZERO, Vector3(across, 0.0, 0.0), sag, 0.03)
	var a: float = _catenary(across, sag)
	for look: int in LOOKS + 1:
		var at: Vector3 = rope.at(float(look) / LOOKS)
		var real: float = a * cosh((at.x - across * 0.5) / a) - a - sag
		assert_almost_eq(at.y, real, 0.03, "at %.1f m" % at.x)


## The `a` of y = a cosh(x / a) for a rope that sags so far.
func _catenary(across: float, sag: float) -> float:
	var low: float = 1.0
	var high: float = 100000.0
	for turn: int in 200:
		var a: float = (low + high) * 0.5
		if a * cosh(across * 0.5 / a) - a > sag:
			low = a
		else:
			high = a
	return low


func test_a_rope_sags_more_the_wider_the_span() -> void:
	assert_almost_eq(HangingRope.sag_over(100.0, 5.0), 5.0, 0.0001)
	assert_almost_eq(HangingRope.sag_over(50.0, 5.0), 1.25, 0.0001)


func test_a_fallen_rope_comes_to_lie_level_on_the_ground() -> void:
	var rope: HangingRope = HangingRope.fallen(Vector3(0.0, 12.0, 0.0), Vector3(14.0, 0.0, 0.0), 0.03)
	assert_almost_eq(rope.at(1.0), Vector3(14.0, 0.0, 0.0), Vector3.ONE * 0.0001)
	var slope: float = (rope.at(1.0).y - rope.at(0.98).y) / 0.28
	assert_almost_eq(slope, 0.0, 0.03)
	for look: int in LOOKS:
		assert_gte(rope.at(float(look) / LOOKS).y, -0.001)


func test_the_frame_of_a_rope_makes_it_of_the_usual_curve() -> void:
	var rope: HangingRope = HangingRope.make(Vector3(3, 9, -4), Vector3(50, 12, 20), 2.4, 0.03)
	for look: int in LOOKS + 1:
		var share: float = float(look) / LOOKS
		var usual: Vector3 = Vector3(share, -4.0 * share * (1.0 - share), 0.0)
		assert_almost_eq(rope.frame() * usual, rope.at(share), Vector3.ONE * 0.001)


func test_every_rope_begins_on_a_saddle_or_on_the_ground() -> void:
	for of_seed: int in FREE:
		var plan: SceneryPlan = plan_of(of_seed)
		for line: SceneryRopeway in ropeways(of_seed):
			for rope: HangingRope in line.ropes:
				for end: Vector3 in [rope.from, rope.to]:
					var over: float = end.y - plan.ground.ground_height(end.x, end.z)
					if over > 0.12 and not _is_on_a_saddle(line, end):
						fail_test("a rope ends %.1f m up in the air at %v" % [over, end])
	pass_test("all of them")


func _is_on_a_saddle(line: SceneryRopeway, end: Vector3) -> bool:
	for support: RopewaySupport in line.supports():
		for side: int in 2:
			var head: Vector3 = support.head(side)
			var hauled: Vector3 = head + Vector3.DOWN * KitLinesTowers.HAUL_UNDER
			if head.distance_to(end) < 0.01 or hauled.distance_to(end) < 0.01:
				return true
	return false


func test_nobody_runs_into_a_rope_or_a_tray_that_hangs() -> void:
	for of_seed: int in FREE:
		var plan: SceneryPlan = plan_of(of_seed)
		for line: SceneryRopeway in ropeways(of_seed):
			for rope: HangingRope in line.ropes:
				if not _is_on_a_saddle(line, rope.to) or not _is_on_a_saddle(line, rope.from):
					continue
				for look: int in range(1, 8):
					var at: Vector3 = rope.at(look / 8.0)
					var over: float = at.y - plan.ground.ground_height(at.x, at.z)
					if over < 1.4:
						fail_test("a rope is %.1f m over the ground at %v" % [over, at])
			for piece: SceneryPiece in line.all_pieces():
				if piece.module == &"line_tray":
					var foot: Vector3 = piece.at.origin
					assert_gte(
						foot.y - plan.ground.ground_height(foot.x, foot.z), rules.lines.tray_clear
					)


func test_towers_stand_as_high_and_as_far_apart_as_they_should() -> void:
	for of_seed: int in FREE:
		for line: SceneryRopeway in ropeways(of_seed):
			for piece: SceneryPiece in line.all_pieces():
				if KitLinesTowers.TOWERS.has(piece.module):
					assert_between(piece.size.y, 9.0, 14.0, piece.module)
					var lean: float = rad_to_deg(piece.at.basis.y.angle_to(Vector3.UP))
					assert_lt(lean, 11.0)


## Up to where somebody could step or jump on to something there is nothing to
## stand on but the stone blocks its legs are on.
func test_nobody_climbs_a_tower() -> void:
	for module: StringName in KitLinesTowers.TOWERS:
		var piece: SceneryPiece = SceneryPiece.make(module, Transform3D.IDENTITY)
		for solid: ScenerySolid in SceneryKit.solids(piece):
			var up: float = solid.at.basis.y.abs().y
			var high: float = solid.at.origin.y + SceneryPlacing.extent(solid).y
			if up > 0.95 and solid.half.y < 0.2:
				assert_true(high < 1.35 or high > 2.4, "%s has a step at %.2f m" % [module, high])


func test_a_viaduct_meets_the_ground_at_both_ends() -> void:
	var found: int = 0
	for of_seed: int in FREE:
		var plan: SceneryPlan = plan_of(of_seed)
		for line: SceneryTramway in tramways(of_seed):
			for bridge: SceneryViaduct in line.bridges.all:
				found += 1 if bridge.is_arched else 0
				var ends: Array[Vector2] = [bridge.start, bridge.end()]
				for index: int in 2:
					var ground: float = plan.ground.ground_height(ends[index].x, ends[index].y)
					assert_almost_eq(bridge.ends[index], ground, 0.35)
				assert_lte(absf(bridge.ends.y - bridge.ends.x) / bridge.count, 0.071)
				if bridge.is_arched:
					assert_between(
						bridge.deepest, rules.lines.viaduct_least, rules.lines.viaduct_most
					)
	assert_gte(found, 8, "there are viaducts")


func test_an_arch_has_fallen_and_its_neighbours_stand() -> void:
	for of_seed: int in FREE:
		for line: SceneryTramway in tramways(of_seed):
			var ends: PackedVector2Array = PackedVector2Array()
			for piece: SceneryPiece in line.all_pieces():
				if piece.module == &"viaduct_end":
					ends.append(Vector2(piece.at.origin.x, piece.at.origin.z))
			if ends.size() == 2:
				# From the torn edge of one to that of the other: nobody jumps that.
				var open: float = ends[0].distance_to(ends[1]) - KitLinesViaduct.PIER * 2.0 - 1.6
				assert_gt(open, 4.4)
			else:
				assert_eq(ends.size(), 0)


func test_track_is_only_drawn() -> void:
	for module: StringName in [
		&"tram_track", &"tram_track_torn", &"tram_sleepers", &"tram_deck",
	]:
		assert_eq(SceneryKit.solids(SceneryPiece.make(module, Transform3D.IDENTITY)).size(), 0)


## On its side it lies so deep in the ash that its top is within reach of an
## animal.
func test_a_wagon_stands_on_the_rails_or_lies_beside_them() -> void:
	var seen: int = 0
	var toppled: int = 0
	for of_seed: int in FREE:
		for line: SceneryTramway in tramways(of_seed):
			for piece: SceneryPiece in line.all_pieces():
				if not TramTrains.WAGONS.has(piece.module):
					continue
				seen += 1
				var at: Vector2 = Vector2(piece.at.origin.x, piece.at.origin.z)
				var off: float = INF
				for index: int in line.path.size() - 1:
					off = minf(off, at.distance_to(Geometry2D.get_closest_point_to_segment(
						at, line.path[index], line.path[index + 1]
					)))
				if piece.at.basis.y.y > 0.7:
					assert_lt(off, 2.0)
					continue
				toppled += 1
				assert_lt(off, 4.5)
				for solid: ScenerySolid in SceneryKit.solids(piece):
					var top: float = solid.at.origin.y + (solid.at.basis.transposed() * Vector3.UP).abs().dot(
						solid.half
					)
					assert_lt(top - line.land.height(at), 1.25)
	assert_gt(seen, 20)
	assert_gt(toppled, 4)


func test_from_afar_a_viaduct_keeps_its_arches_and_a_tower_its_legs() -> void:
	var lists: Dictionary[StringName, PackedFloat32Array] = LineBlocks.empty()
	LineBlocks.add(SceneryPiece.make(&"viaduct_bay", Transform3D.IDENTITY), lists)
	assert_eq(lists[LineBlocks.ARCH].size(), 2 * ScatterKit.FLOATS_EACH)
	assert_eq(lists[LineBlocks.FURTHER].size(), 2 * ScatterKit.FLOATS_EACH)
	for module: StringName in KitLinesTowers.TOWERS:
		lists = LineBlocks.empty()
		LineBlocks.add(SceneryPiece.make(module, Transform3D.IDENTITY), lists)
		var count: int = lists[LineBlocks.FURTHER].size() / ScatterKit.FLOATS_EACH
		assert_between(count, 4, LineBlocks.MOST.y, module)
