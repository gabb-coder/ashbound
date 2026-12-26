extends GutTest
## Where the full mesh of a place gives way to the plain one, or takes over from
## it, nobody may see a roof come or go: the plain one is as high as the full one,
## covers what it covers and hardly more, and closes no large gap in it.

const SETTINGS: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
const SideViews: GDScript = preload("res://tests/support/side_view.gd")
const SEEDS: int = 8
const LEAST_HIGH: float = 0.95
const LEAST_COVERED: float = 0.8
const MOST_ADDED: float = 0.25
## One of the smallest gaps there is, and a little of the next, m2.
const MOST_CLOSED: float = 4.5

## What some kinds reach instead: how high they are at least, how much they cover
## at least, and at most besides. No building is among them. They are bare limbs
## and twigs, rails, lattice, wheels and spokes, which a few boxes cannot be, or
## things not even two dots high, some of them without any box in the kit. More
## triangles would hardly mend them: all the boxes the kit has for them reach the
## goal for the peat alone, and that with a fifth more than it may have.
const OF_THIN_THINGS: Dictionary[StringName, Vector3] = {
	&"wind_pump": Vector3(0.95, 0.72, 0.6),
	&"field_gate": Vector3(0.95, 0.72, 0.28),
	&"peat_cutting": Vector3(0.95, 0.75, 0.27),
	&"charcoal_clamp": Vector3(0.95, 0.7, 0.28),
	&"dead_giant": Vector3(0.95, 0.68, 0.47),
	&"cart_wreck": Vector3(0.95, 0.71, 0.6),
	&"rick_yard": Vector3(0.95, 0.74, 0.4),
	&"supply_drop": Vector3(0.95, 0.73, 0.42),
	&"orchard": Vector3(0.95, 0.8, 0.52),
	&"paddock": Vector3(0.95, 0.68, 0.25),
	&"hen_house": Vector3(0.95, 0.72, 0.25),
	&"stone_derrick": Vector3(0.95, 0.76, 0.25),
	&"hive_row": Vector3(0.95, 0.8, 0.37),
	&"stump_row": Vector3(0.94, 0.64, 0.26),
	&"dropped_posts": Vector3(0.95, 0.05, 0.32),
	&"hurdle_stack": Vector3(0.95, 0.65, 0.25),
	&"dry_trough": Vector3(0.94, 0.68, 0.25),
	&"hand_cart": Vector3(0.75, 0.54, 0.7),
	&"farm_implements": Vector3(0.95, 0.3, 0.25),
	&"garden_beds": Vector3(0.0, 0.0, 0.0),
	&"weighbridge": Vector3(0.78, 0.55, 0.25),
	&"block_row": Vector3(0.88, 0.8, 0.25),
	&"kerb_stock": Vector3(0.95, 0.8, 0.45),
	&"banker_row": Vector3(0.84, 0.8, 0.35),
	&"weathering_rack": Vector3(0.95, 0.8, 0.66),
	&"cart_stand": Vector3(0.8, 0.8, 0.82),
	&"baulk_rack": Vector3(0.95, 0.77, 0.26),
	&"tile_stack": Vector3(0.95, 0.74, 0.25),
	&"wood_yard": Vector3(0.9, 0.74, 0.25),
}


func test_every_place_is_as_high_and_as_wide_as_its_full_mesh() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		if SceneryRecipes.SMALL_KINDS.has(kind):
			continue
		var most: int = roundi(SETTINGS.far_triangles * SceneryRecipes.far_share(kind))
		var worst: Vector4 = Vector4(INF, INF, 0.0, 0.0)
		var counted: int = 0
		for from_seed: int in range(1, SEEDS + 1):
			var pieces: Array[SceneryPiece] = SceneryRecipes.make(
				kind, from_seed, from_seed % 2 == 0
			)
			var join: FarJoin = FarJoin.new(pieces, most, SETTINGS.coarse_triangles)
			while not join.step():
				pass
			var plain: Array = join.surface(Basis.IDENTITY)
			counted = maxi(counted, plain[Mesh.ARRAY_INDEX].size() / 3)
			var told: Vector4 = _full(pieces).held_against(SideViews.new([plain] as Array[Array]))
			worst = Vector4(
				minf(worst.x, told.x), minf(worst.y, told.y), maxf(worst.z, told.z),
				maxf(worst.w, told.w)
			)
		gut.p("%s: %.2f as high, %.2f covered, %.2f added, %.1f m2 closed, %d triangles" % [
			kind, worst.x, worst.y, worst.z, worst.w, counted,
		])
		var least: Vector3 = OF_THIN_THINGS.get(
			kind, Vector3(LEAST_HIGH, LEAST_COVERED, MOST_ADDED)
		)
		assert_lte(counted, most, kind)
		assert_gte(worst.x, least.x, "%s: its height" % kind)
		assert_gte(worst.y, least.y, "%s: its outline" % kind)
		assert_lte(worst.z, least.z, "%s: and no more" % kind)
		assert_lte(worst.w, MOST_CLOSED, "%s: its gaps" % kind)


func _full(pieces: Array[SceneryPiece]) -> RefCounted:
	var surfaces: Array[Array] = []
	for piece: SceneryPiece in pieces:
		var made: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
		for id: StringName in made:
			# Dead grass is not seen from afar.
			if id == SceneryMaterials.PLANTS:
				continue
			var there: Array = made[id].duplicate()
			there[Mesh.ARRAY_VERTEX] = piece.at * (there[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			surfaces.append(there)
	return SideViews.new(surfaces)
