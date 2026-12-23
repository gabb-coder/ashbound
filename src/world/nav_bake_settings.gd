class_name NavBakeSettings
extends Resource
## How the host bakes the ground monsters find their way over. Distances are
## metres in canonical world space, angles degrees.

@export_group("Voxels")
## Width of one voxel of the bake, and of a cell of the navigation map, m.
@export var cell_size: float = 0.25
## Height of one voxel of the bake and of a map cell, m. agent_max_climb is
## kept a whole number of these: the bake floors any other climb and warns.
@export var cell_height: float = 0.1

@export_group("Agent")
## Clearance kept from walls and drops, m.
@export var agent_radius: float = 0.5
## Headroom needed to pass under something, m.
@export var agent_height: float = 1.0
## Tallest ledge walked straight up, m.
@export var agent_max_climb: float = 0.2
## Steepest ground still walked on, degrees.
@export_range(0.0, 90.0) var agent_max_slope: float = 40.0

@export_group("Source")
## Physics ticks the baker keeps looking for collision faces after the first
## try finds none (a CSG shape builds its faces after it enters the tree),
## ticks. Then it warns once and gives up.
@export var max_source_retries: int = 10
## The canonical box baked when the caller has no box of its own, m: the
## sandbox's arena and both monster dens, out to the edge of the level's own
## ground on three sides. It must not reach past that (TerrainSettings.pad):
## the ground beyond comes and goes with the players.
@export var default_bounds: AABB = AABB(Vector3(-128.0, -2.0, -170.0), Vector3(256.0, 24.0, 298.0))
