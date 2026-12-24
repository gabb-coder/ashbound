class_name SiteNav
extends Resource
## The ground monsters find their way over at one place of the story, baked
## beforehand (tools/story/bake_site_nav.gd) and loaded with it
## (NavBaker.start_prepared): the place's solids never change, and the land
## under it is that of one seed.

## Where the mesh's own (0, 0, 0) is, canonical.
@export var origin: Vector3 = Vector3.ZERO
@export var mesh: NavigationMesh
## GameState.ground_seed of the land it was baked from. In any other it means
## nothing.
@export var ground_seed: int = 0
## Which levelled places that land had (SiteLayout.hash_of); 0 for none.
@export var land_hash: int = 0
## What it was baked from (NavSource.hash_of): baked anew from the place as it
## is now, a different one says the map is out of date.
@export var source_hash: int = 0


## Whether it was baked from `land`.
func is_of(land: TerrainGenerator) -> bool:
	return ground_seed == land.ground_seed and land_hash == SiteLayout.hash_of(land.layout)


## Whether it was baked from the land there is here now, levelled places and
## all. Without streamed ground only the seed can be told.
func is_of_land_here() -> bool:
	if ChunkManager.active != null:
		return is_of(ChunkManager.active.generator)
	return ground_seed == GameState.ground_seed
