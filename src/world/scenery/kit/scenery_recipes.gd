class_name SceneryRecipes
extends RefCounted
## The small places the kit's modules are put together into: a sheepfold, a
## cart that broke down. The only place that lists them by name. The same kind
## from the same seed is the same place on every peer.

## Places out in the open land, one to a square of it. How often each comes
## and what ground it likes is in SceneryRules.kinds.
const HILL_KINDS: Array[StringName] = [
	&"tor", &"hay_barn", &"wall_corner", &"sheepfold", &"wind_pump", &"field_gate",
	&"stone_hut", &"lime_kiln", &"quarry", &"peat_cutting", &"charcoal_clamp",
	&"lambing_shelter", &"cairn", &"dead_giant", &"cart_wreck", &"rick_yard", &"supply_drop",
	&"house", &"farmstead", &"hamlet", &"mill", &"engine_house", &"granary", &"hall",
]
## Of these, where people lived until they left: houses, and what stood among
## them (RecipesHamlet).
const HAMLET_KINDS: Array[StringName] = [
	&"house", &"farmstead", &"hamlet", &"mill", &"engine_house", &"granary", &"hall",
	&"lone_gable", &"shut_byre", &"roofless_byre", &"house_corner",
]
## What stands by itself on brows and hillsides, one to a chunk at most
## (RecipesOutlying).
const OUTLYING_KINDS: Array[StringName] = [
	&"tower_stump", &"gable_fold", &"crag", &"hill_fold", &"stone_man", &"dead_stand",
]
## What lies between them, so that no piece of open land is bare.
const SMALL_KINDS: Array[StringName] = [
	&"fallen_trunk", &"boulder_trio", &"wall_end", &"cart_wheel", &"stump_group",
	&"lone_gable", &"shut_byre", &"roofless_byre", &"house_corner",
	&"tower_stump", &"gable_fold", &"crag", &"hill_fold", &"stone_man", &"dead_stand",
]
## What stands along the valley's track and round the farm.
const FARM_KINDS: Array[StringName] = [
	&"wall_gateway", &"stump_row", &"fallen_rock", &"dropped_posts", &"hurdle_stack",
	&"dry_trough", &"hand_cart", &"hen_house", &"farm_implements", &"garden_beds", &"paddock",
]
## What is only found round a farm somebody lived on (RecipesFields).
const FIELD_KINDS: Array[StringName] = [&"orchard", &"hive_row", &"hay_field", &"wood_yard"]
## The plant, the stock and the gates of the stone works.
const YARD_KINDS: Array[StringName] = [
	&"stone_derrick", &"water_tank", &"weighbridge", &"loading_gantry", &"sheerlegs",
	&"block_row", &"kerb_stock", &"banker_row", &"spoil_tip", &"weathering_rack",
	&"cart_stand", &"baulk_rack", &"tile_stack", &"oil_drums", &"gate_pier",
]
## How far each reaches from its middle, m; ANY_RADIUS where none is given.
## None in the open land reaches further than SceneryRules.site_radius.
const RADIUS: Dictionary[StringName, float] = {
	&"tor": 9.6, &"hay_barn": 8.0, &"wall_corner": 10.0, &"sheepfold": 11.2, &"wind_pump": 7.6,
	&"field_gate": 10.4, &"stone_hut": 9.8, &"lime_kiln": 8.6, &"quarry": 9.2,
	&"peat_cutting": 11.4, &"charcoal_clamp": 11.4, &"lambing_shelter": 8.4, &"cairn": 4.8,
	&"dead_giant": 9.0, &"cart_wreck": 8.0, &"rick_yard": 9.0, &"supply_drop": 8.0,
	&"wall_gateway": 12.0, &"stump_row": 9.8, &"paddock": 9.4, &"stone_derrick": 9.2,
	&"water_tank": 7.0, &"loading_gantry": 8.0, &"block_row": 9.2, &"spoil_tip": 11.6,
	&"orchard": 12.0, &"hay_field": 7.6,
	&"house": 12.0, &"farmstead": 18.0, &"hamlet": 28.0, &"mill": 15.0, &"engine_house": 13.0,
	&"granary": 10.6, &"hall": 13.0,
	&"lone_gable": 5.6, &"shut_byre": 5.0, &"roofless_byre": 7.0, &"house_corner": 7.0,
	&"tower_stump": 5.4, &"gable_fold": 7.1, &"crag": 6.7,
	&"hill_fold": 5.9, &"stone_man": 4.4, &"dead_stand": 6.2,
}
const ANY_RADIUS: float = 6.0
## A place with many houses has more to show from afar: so many times as many
## triangles as any other.
const FAR_SHARE: Dictionary[StringName, float] = {
	&"hamlet": 3.0, &"farmstead": 1.6, &"orchard": 1.6,
}
## None of these has loose things lying about: they have their own.
const TIDY: Array[StringName] = [
	&"weighbridge", &"gate_pier", &"block_row", &"garden_beds", &"wall_gateway", &"oil_drums", &"banker_row",
	&"kerb_stock", &"sheerlegs", &"stone_derrick", &"loading_gantry", &"tile_stack", &"baulk_rack", &"water_tank",
	&"spoil_tip", &"weathering_rack", &"cart_stand", &"paddock", &"fallen_rock", &"boulder_trio", &"cart_wheel",
	&"stump_group", &"stump_row", &"hen_house", &"hurdle_stack", &"tor", &"cairn", &"supply_drop",
	&"orchard", &"hive_row", &"hay_field", &"wood_yard",
	&"hamlet", &"lone_gable", &"shut_byre", &"roofless_byre", &"house_corner",
	&"tower_stump", &"gable_fold", &"crag", &"hill_fold", &"stone_man", &"dead_stand",
]
const OF_STONE: Array[StringName] = [
	&"hay_barn", &"wall_corner", &"sheepfold", &"field_gate", &"stone_hut", &"lime_kiln", &"lambing_shelter",
	&"cairn", &"rick_yard",
]


static func kinds() -> Array[StringName]:
	return HILL_KINDS + SMALL_KINDS + FARM_KINDS + YARD_KINDS + FIELD_KINDS


## Nothing of a place of this kind lies further than this from its middle, m.
static func radius(kind: StringName) -> float:
	return RADIUS.get(kind, ANY_RADIUS)


static func far_share(kind: StringName) -> float:
	return FAR_SHARE.get(kind, 1.0)


## The place, in its own frame: its middle at the origin, y 0 the ground.
## `is_old`: KitPlace.is_old.
static func make(
	kind: StringName, from_seed: int, is_old: bool = false
) -> Array[SceneryPiece]:
	var place: KitPlace = begin(kind, from_seed, is_old)
	while place.build_more():
		pass
	return finish(place)


## The place as its recipe has it, without the loose things that lie about it
## and before it is known whether it is the mirror image: make() in two parts.
static func begin(kind: StringName, from_seed: int, is_old: bool = false) -> KitPlace:
	var place: KitPlace = KitPlace.new(kind, from_seed)
	place.is_old = is_old
	if YARD_KINDS.has(kind):
		RecipesYard.build(place, kind)
	elif HAMLET_KINDS.has(kind):
		RecipesHamlet.build(place, kind)
	elif OUTLYING_KINDS.has(kind):
		RecipesOutlying.build(place, kind)
	elif FIELD_KINDS.has(kind):
		RecipesFields.build(place, kind)
	elif OF_STONE.has(kind):
		RecipesStonePlaces.build(place, kind)
	elif HILL_KINDS.has(kind):
		RecipesWildPlaces.build(place, kind)
	else:
		RecipesSmall.build(place, kind)
	return place


static func finish(place: KitPlace) -> Array[SceneryPiece]:
	return place.done(0.0 if TIDY.has(place.kind) else radius(place.kind))
