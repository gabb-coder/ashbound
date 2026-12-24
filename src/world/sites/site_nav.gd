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
## What it was baked from (NavSource.hash_of): baked anew from the place as it
## is now, a different one says the map is out of date.
@export var source_hash: int = 0
