class_name SceneryCase
extends GutTest
## Shared by the tests of what fills the land: whole worlds, planned once for
## all of them, and what stands in them.

const STORY_SEED: int = 4871
## Three worlds of free roam and the story's.
const SEEDS: Array[int] = [1, 77, 4242, STORY_SEED]
const CHUNK: int = TerrainSettings.CHUNK_SIZE
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")
const SITES: SiteLayout = preload("res://src/world/sites/story_sites.tres")
## The chunks round the yard that are looked at, all of the story's valley
## among them.
const LOW: Vector2i = Vector2i(-14, -18)
const HIGH: Vector2i = Vector2i(10, 8)

static var _plans: Dictionary[int, SceneryPlan] = {}

var rules: SceneryRules = load("res://src/world/scenery/default_scenery_rules.tres")


## A plan nobody has asked anything yet.
func new_plan(of_seed: int) -> SceneryPlan:
	var is_story: bool = of_seed == STORY_SEED
	var ground: TerrainGenerator = TerrainGenerator.new(
		TERRAIN, of_seed, SITES if is_story else null
	)
	return SceneryPlan.new(ground, rules, rules.layout_of(is_story, of_seed))


## One that is shared.
func plan_of(of_seed: int) -> SceneryPlan:
	if not _plans.has(of_seed):
		_plans[of_seed] = new_plan(of_seed)
	return _plans[of_seed]


## The chunks round the yard, row by row.
func coords(low: Vector2i = LOW, high: Vector2i = HIGH) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for x: int in range(low.x, high.x):
		for z: int in range(low.y, high.y):
			found.append(Vector2i(x, z))
	return found


## The highest point of box `index` of `cell`.
static func top(cell: SceneryCell, index: int) -> float:
	return cell.boxes[index].origin.y + _extent(cell, index).y


static func _extent(cell: SceneryCell, index: int) -> Vector3:
	return SceneryPlacing.extent(
		ScenerySolid.make(cell.boxes[index], cell.halves[index], cell.surfaces[index])
	)
