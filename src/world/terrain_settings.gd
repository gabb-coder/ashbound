class_name TerrainSettings
extends Resource
## The shape of the ground, and what it is made of. Together with a seed it
## decides the height of every point of the world (TerrainGenerator).
## Distances are metres in canonical world space, angles degrees.
##
## Every peer works the ground out for itself, so two peers with different
## values here stand on different ground.

## Side of one chunk of ground, m.
const CHUNK_SIZE: int = 64

@export_group("Pad")
## The ground the arena stands on: exactly level at height 0, whatever the
## seed. Its edges lie on chunk borders, so that a chunk is either all pad or
## none of it. m, x and z.
@export var pad: Rect2 = Rect2(-128.0, -192.0, 256.0, 320.0)
## How far out from the pad the ground takes to reach its full relief, m.
@export var blend: float = 320.0

@export_group("Hills")
## Long rolling ground: how far it rises above and falls below level, m.
@export var hill_height: float = 34.0
## Length of the longest of those waves, m.
@export var hill_wavelength: float = 620.0
## Layers of ever shorter waves (each half as long and half as high).
@export var hill_octaves: int = 3

@export_group("Ridges")
## Height of the crests that stand on the hills, m.
@export var ridge_height: float = 42.0
## Distance from one crest to the next, m.
@export var ridge_wavelength: float = 640.0
@export var ridge_octaves: int = 3
## How many times shorter the waves of each layer of crests are than those of
## the last. Not a whole number: such layers would all have a crest at the
## same regular points, and every one of those would be a summit.
@export var ridge_layer_ratio: float = 1.77

@export_group("Bumps")
## Unevenness underfoot: how far it rises and falls, m.
@export var bump_height: float = 0.8
## Length of the longest bumps, m.
@export var bump_wavelength: float = 38.0
@export var bump_octaves: int = 3

@export_group("Rim")
## Distance from the canonical origin at which the ground starts to rise
## into the wall that ends the world, m.
@export var rim_start: float = 7680.0
## Distance at which the wall has reached its full height, m. Part of the way
## up it is steeper than anyone can climb, all the way round.
@export var rim_end: float = 8192.0
## Height of the wall, m.
@export var rim_height: float = 600.0

@export_group("Steepness")
## No ground rises faster than this, metres for each metre across. A ray
## crosses open air in strides worked out from it (TerrainGenerator.cast), so
## with a value the ground exceeds, a ray could pass through a hill.
@export var steepest_rise: float = 3.0

@export_group("Surface")
## What gentle ground is made of.
@export var soil: SurfaceMaterial
## What shows through where the ground is too steep to hold soil.
@export var rock: SurfaceMaterial
## Slope at which rock starts to show through the soil, degrees.
@export_range(0.0, 90.0) var rock_slope_start: float = 32.0
## Slope from which there is only rock, degrees.
@export_range(0.0, 90.0) var rock_slope_full: float = 40.0


## The chunk (x, z) is in: its lowest corner in whole chunks.
static func chunk_at(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CHUNK_SIZE), floori(z / CHUNK_SIZE))


## Whether chunk `coord` is part of the pad.
func is_pad(coord: Vector2i) -> bool:
	return pad.encloses(Rect2(coord * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE))
