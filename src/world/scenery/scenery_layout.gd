class_name SceneryLayout
extends Resource
## What one world has of its own beside the rules that hold everywhere: what
## has been put down by hand, what must stand near the yard, and what stays
## clear. Distances are metres, places canonical.
##
## It holds only what no other resource does. Where the story puts people
## comes from the story's own places, so that a wake spot that moves takes its
## clearing along.

## The seed of the ground it was made for (GameState.ground_seed); 0 for any.
@export var world_seed: int = 0

@export_group("Put down by hand")
## Places and things at a fixed spot, in canonical coordinates, on the ground.
@export var fixed: SceneryArrangement
## Trees and the like put down by the dozen.
@export var groves: Array[SceneryGrove] = []

@export_group("Lines")
## Whether ropeways and tramways cross the open land by themselves
## (SceneryLines).
@export var has_seeded_lines: bool = false
## Where those that lead to the yard end, x and z: the ropeways from the
## east, the west and the north, then the tramway from the south.
@export var line_gates: PackedVector2Array = PackedVector2Array()
## Ropeways and tramways laid by hand, their points canonical.
@export var lines: Array[SceneryLineEntry] = []

@export_group("Round the yard")
## Each has one place in it, whatever the seed: the best spot of its box
## (x and z).
@export var ring_boxes: Array[Rect2] = []
## What stands in them, in this order; the seed decides which is first.
@export var ring_kinds: Array[StringName] = []
## Two loose rows of burnt trees along the longer side of each (x and z).
@export var belts: Array[Rect2] = []
## From tree to tree in a row, and the share of them that is missing.
@export var belt_spacing: float = 4.0
@export_range(0.0, 1.0) var belt_gaps: float = 0.2
@export var belt_figures: Array[StringName] = [
	&"tree_tall", &"tree_forked", &"tree_broken", &"tree_leaning",
]
@export_range(1, 5) var belt_smallest: int = 3
@export_range(1, 5) var belt_largest: int = 5

@export_group("Kept clear")
@export var keep_clear: Array[SceneryKeepClear] = []
## No place of the ring and none that chance puts down stands nearer than this
## to a leg of the story's walk (the way from one Standing Man to the next).
@export var clear_of_legs: float = 30.0

@export_group("The story's places")
## Where its chapters happen: nothing solid stands where any of them puts a
## player or a Standing Man, nor on the way from man to man, nor between one
## man's eyes and the next.
@export var chapters: Array[ChapterPlaces] = []
@export var takes_starts: bool = true
@export var takes_wakes: bool = true
@export var takes_men: bool = true
## The levelled places: scenery keeps off all of each, slope and all.
@export var sites: SiteLayout
@export var takes_stamps: bool = true
## How far in from the edge of the level ground plants have come back, m, by
## the name of the place. A place that is not named here is bare up to its edge.
@export var grown_in: Dictionary[StringName, float] = {}
## How much stays clear round a start spot, a wake spot and a man, and to
## either side of a leg.
@export var clear_of_start: float = 4.0
@export var clear_of_wake: float = 2.5
@export var clear_of_man: float = 8.0
@export var clear_of_leg: float = 4.0
## Nothing upright and narrow that chance puts down stands nearer to a man, or
## to a leg, than this: it could be taken for another.
@export var alone_round_man: float = 25.0


## Whether it was made for the ground of `ground_seed`.
func fits(ground_seed: int) -> bool:
	return world_seed == 0 or world_seed == ground_seed
