class_name ScatterKit
extends RefCounted
## What stands and lies about in the open by the thousand: burnt trees,
## boulders, stumps, lengths of field wall, stones, litter. The only place that
## lists the figures by name. Each comes in SIZES sizes.
##
## Where a figure is solid is known without any mesh (ScatterBoxes), so that a
## server without a screen can ask. The meshes are built by
## tools/models/build_scatter.py.
##
## What an instance says of itself, as SceneryPlan.scatter() hands it out:
##   transform  canonical, foot on the ground, scaled evenly by scale_of()
##   colour     a tint on the figure's own, 1 at most; its alpha is the share
##              of the figure's own burn that shows
##   custom     x: how much less ash lies on it than the figure has (0 to 1),
##              y: a number of its own (0 to 1), z: 0; whoever draws it writes
##              into it what it came with (LateBatches), w: how high the whole
##              is that it is a block of, m, or 0 (sinking.gdshaderinc)
## 20 floats each, as MultiMesh.buffer wants them with colour and custom data.

const SIZES: int = 5
const FLOATS_EACH: int = 20

const TREES: StringName = &"trees"
const BOULDERS: StringName = &"boulders"
const STUMPS: StringName = &"stumps"
const WALLS: StringName = &"walls"
const STONES: StringName = &"stones"
const LITTER: StringName = &"litter"
const BUSHES: StringName = &"bushes"
const COVER: StringName = &"cover"
const LAYERS: Array[StringName] = [
	TREES, BOULDERS, STUMPS, WALLS, STONES, LITTER, BUSHES, COVER,
]
## Never solid: they come from streams of chance of their own, so that a
## browser may have fewer of them.
const DRAWN_ONLY: Array[StringName] = [STONES, LITTER, BUSHES, COVER]

## The figures of each layer:
##   tree_tall     a bare fir spar, 10 m        tree_forked   an ash in two, 8.3 m
##   tree_broken   a great split oak, 7 m       tree_young    a birch of three stems, 6 m
##   tree_leaning  a thorn bent toward its +x, 5.5 m
##   tree_pine     an old pine, bare to its crown, 11 m
##   tree_thicket  a clump of seven whips, 4.9 m, too close to get through
##   boulder_outcrop  beds of rock that come out of the ground and rise toward
##                 its -x; log_rooted  a thrown tree, its roots up at its -x
##   stone_family  a stone let into the ground with smaller ones round it
##   roots         those of a tree, where they come out of the ground
## What covers the ground, a patch of many plants each, waist high at most and
## thin enough to see and to walk through:
##   swathe        low wire grass, laid over by the wind, and tall_grass that
##                 has run to seed: both toward their +x
##   trodden       short tufts and straw, for where people walk
##   tussock       hummocks of old grass, ash caked on their crowns
##   bracken       fronds gone down, brown        ling    dead heather
##   stalks        docks and thistles, dry        scrub   one bush of gorse
## Logs and lengths of wall lie along their x. A wall is 2 m long, and one
## meets the next end to end, whichever way round.
const FIGURES: Dictionary[StringName, Array] = {
	TREES: [&"tree_tall", &"tree_forked", &"tree_broken", &"tree_leaning", &"tree_young",
		&"tree_pine", &"tree_thicket"],
	BOULDERS: [&"boulder_round", &"boulder_slab", &"boulder_split", &"boulder_tall",
		&"boulder_outcrop"],
	STUMPS: [&"stump_low", &"stump_torn", &"log_long", &"log_broken", &"log_rooted"],
	WALLS: [&"wall_whole", &"wall_low", &"wall_rubble"],
	STONES: [&"stone_flat", &"stone_round", &"stone_sharp", &"stone_scree", &"stone_family",
		&"pebble_drift", &"slate_shards"],
	LITTER: [&"stick_heap", &"twig_litter", &"roots"],
	BUSHES: [&"scrub"],
	COVER: [&"swathe", &"trodden", &"tall_grass", &"tussock", &"bracken", &"ling", &"stalks"],
}
## What a body goes through and is seen through: only drawn, though it is higher
## than a step.
const PLANTS: Array[StringName] = [
	&"scrub", &"swathe", &"tall_grass", &"tussock", &"bracken", &"ling", &"stalks",
]
## The box round what shows of each at its middle size, its foot at the
## origin, m.
const BODY: Dictionary[StringName, Vector3] = ScatterBoxes.BODY
## How large each size is, beside the middle one.
const SCALES: PackedFloat32Array = [0.75, 0.87, 1.0, 1.17, 1.4]
## A top lower than this over its foot is never solid, m.
const LEAST_SOLID: float = 0.5

const MATERIALS: Dictionary[StringName, StringName] = {
	TREES: SceneryMaterials.BARK, BOULDERS: SceneryMaterials.ROCK, STUMPS: SceneryMaterials.BARK,
	WALLS: SceneryMaterials.MASONRY, STONES: SceneryMaterials.LOOSE_STONE,
	LITTER: SceneryMaterials.BARK,
	BUSHES: SceneryMaterials.BARK, COVER: SceneryMaterials.PLANTS,
}
## What is not of the same as the rest of its layer.
const OTHER_MATERIALS: Dictionary[StringName, StringName] = {
	&"twig_litter": SceneryMaterials.PLANTS,
}
## From how far off the middle and the far figure take over, how far it is
## drawn and how far off it casts a shadow, m: on the desktop, in a browser.
const REACH: Dictionary[StringName, Array] = {
	TREES: [Vector4(36.0, 100.0, 600.0, 150.0), Vector4(14.0, 38.0, 540.0, 70.0)],
	BOULDERS: [Vector4(70.0, 70.0, 400.0, 100.0), Vector4(38.0, 38.0, 360.0, 60.0)],
	STUMPS: [Vector4(90.0, 90.0, 90.0, 60.0), Vector4(70.0, 70.0, 70.0, 40.0)],
	WALLS: [Vector4(120.0, 120.0, 500.0, 100.0), Vector4(100.0, 100.0, 500.0, 90.0)],
	STONES: [Vector4(36.0, 36.0, 80.0, 0.0), Vector4(13.0, 13.0, 42.0, 0.0)],
	LITTER: [Vector4(45.0, 45.0, 45.0, 0.0), Vector4(36.0, 36.0, 36.0, 0.0)],
	BUSHES: [Vector4(25.0, 25.0, 110.0, 40.0), Vector4(13.0, 13.0, 90.0, 24.0)],
	COVER: [Vector4(24.0, 24.0, 80.0, 0.0), Vector4(10.0, 10.0, 58.0, 0.0)],
}
## What is a drift of many small ones is not to be told from the ground further
## off. A clump of whips needs its twigs only close by.
const OTHER_REACH: Dictionary[StringName, Array] = {
	&"stone_family": [Vector4(22.0, 22.0, 70.0, 0.0), Vector4(10.0, 10.0, 45.0, 0.0)],
	&"pebble_drift": [Vector4(28.0, 28.0, 28.0, 0.0), Vector4(14.0, 14.0, 14.0, 0.0)],
	&"slate_shards": [Vector4(32.0, 32.0, 32.0, 0.0), Vector4(18.0, 18.0, 18.0, 0.0)],
	&"roots": [Vector4(30.0, 30.0, 30.0, 0.0), Vector4(10.0, 10.0, 10.0, 0.0)],
	&"twig_litter": [Vector4(40.0, 40.0, 40.0, 0.0), Vector4(10.0, 10.0, 10.0, 0.0)],
	&"trodden": [Vector4(34.0, 34.0, 34.0, 0.0), Vector4(10.0, 10.0, 10.0, 0.0)],
	&"stone_scree": [Vector4(28.0, 28.0, 120.0, 0.0), Vector4(18.0, 18.0, 90.0, 0.0)],
	&"tree_thicket": [Vector4(26.0, 80.0, 500.0, 70.0), Vector4(13.0, 38.0, 400.0, 40.0)],
}
## Where its thinner limbs are less than a dot of the screen, m: from here on
## only the trunk of a tree is left, or the stems of a bush, and its longest
## limbs. On the desktop, in a browser.
const AFAR_FROM: Dictionary[StringName, Vector2] = {
	TREES: Vector2(260.0, 170.0), BUSHES: Vector2(48.0, 36.0),
}
## From here on that casts the shadow of a tree as well, m: the edge of a
## shadow is softer there than a limb is thick. Not where shadows end soon after.
const AFAR_SHADOW_FROM: float = 60.0
const SHRINK_SHARE: float = 0.07
const MESH_PATH: String = "res://assets/models/scenery/%s_%s.res"

const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")


static func layers() -> Array[StringName]:
	return LAYERS


## The figures of `layer`, or of all of them.
static func figures(layer: StringName = &"") -> Array[StringName]:
	var found: Array[StringName] = []
	for one: StringName in LAYERS:
		if layer.is_empty() or one == layer:
			found.append_array(FIGURES[one])
	return found


## The layer `figure` belongs to, or empty.
static func layer_of(figure: StringName) -> StringName:
	for layer: StringName in LAYERS:
		if FIGURES[layer].has(figure):
			return layer
	return &""


## How much larger than its mesh `figure` is in size 1 to SIZES. A length of
## wall has only one, or it would not meet the next.
static func scale_of(figure: StringName, size: int) -> float:
	return 1.0 if FIGURES[WALLS].has(figure) else SCALES[size - 1]


## How far it reaches from its foot across the ground in that size, m: a tree
## by its trunk as far up as that is solid, not by its limbs.
static func radius(figure: StringName, size: int) -> float:
	return ScatterBoxes.REACH[figure] * scale_of(figure, size)


## Where it is solid in that size, its foot at the origin: the boxes have the
## size already, so whoever puts one down turns and moves it but scales
## nothing. Empty for what is only drawn. Trunks are solid as far up as anyone
## reaches, limbs and roots not at all.
static func solids(figure: StringName, size: int) -> Array[ScenerySolid]:
	var made: Array[ScenerySolid] = []
	if not ScatterBoxes.SOLID.has(figure):
		return made
	var layer: StringName = layer_of(figure)
	var surface: SurfaceMaterial = WOOD if layer == TREES or layer == STUMPS else STONE
	var by: float = scale_of(figure, size)
	var told: PackedFloat32Array = PackedFloat32Array(ScatterBoxes.SOLID[figure])
	for first: int in range(0, told.size(), ScatterBoxes.NUMBERS_EACH):
		# The last digit of what was written down is not to skew the box.
		var turn: Basis = Basis(
			_three(told, first), _three(told, first + 3), _three(told, first + 6)).orthonormalized()
		made.append(ScenerySolid.make(
			Transform3D(turn, _three(told, first + 9) * by), _three(told, first + 12) * by, surface))
	return made


## What it looks like. Only where something is drawn: it loads meshes.
static func look(figure: StringName, is_browser: bool) -> ScatterLook:
	var layer: StringName = layer_of(figure)
	var reach: Vector4 = OTHER_REACH.get(figure, REACH[layer])[1 if is_browser else 0]
	var made: ScatterLook = ScatterLook.new()
	made.material = OTHER_MATERIALS.get(figure, MATERIALS[layer])
	made.near = _mesh(figure, &"near", made.material)
	made.mid = _mesh(figure, &"mid", made.material)
	made.far = _mesh(figure, &"far", made.material)
	if AFAR_FROM.has(layer) and is_finite(AFAR_FROM[layer][1 if is_browser else 0]):
		made.afar = _mesh(figure, &"afar", made.material)
		made.afar_from = AFAR_FROM[layer][1 if is_browser else 0]
		if reach.w >= AFAR_SHADOW_FROM * 2.0:
			made.shadow_afar_from = AFAR_SHADOW_FROM
	made.proxy = _mesh(figure, &"proxy", made.material)
	made.mid_from = reach.x
	made.far_from = reach.y
	made.draw_to = reach.z
	made.shrink = reach.z * SHRINK_SHARE
	made.shadow_to = reach.w
	return made


## Null if it has no such level.
static func _mesh(figure: StringName, level: StringName, material: StringName) -> ArrayMesh:
	var path: String = MESH_PATH % [figure, level]
	if not ResourceLoader.exists(path):
		return null
	var mesh: ArrayMesh = load(path)
	mesh.surface_set_material(0, SceneryMaterials.of(material))
	return mesh


static func _three(numbers: PackedFloat32Array, first: int) -> Vector3:
	return Vector3(numbers[first], numbers[first + 1], numbers[first + 2])
