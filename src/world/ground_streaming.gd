class_name GroundStreaming
extends Resource
## How much ground a peer keeps round its players, and how long each frame it
## may spend making more. Times are milliseconds of one drawn frame.

@export_group("Collision")
## Chunks kept solid on every side of the chunk a player is in. One makes a
## block of 3 × 3, whose edge is never nearer than a chunk (64 m).
@export var load_ring: int = 1
## A chunk goes once it is more than this many chunks from every player.
## Above `load_ring`, so that walking along a border does not make and drop
## the same ground over and over.
@export var unload_ring: int = 2

@export_group("Drawn tiles")
## How far off ground is drawn, m. The haze leaves half a hundredth of its
## contrast there.
@export var view_distance: float = 4096.0
## Side of the smallest tile, whole m. Every tile has the same number of
## heights (TerrainTile.QUADS), so this one has one every metre and is the same
## ground as the collision; each next size has half the detail.
@export var smallest_tile: int = 32
## Sizes of tile, each twice the last.
@export var tile_sizes: int = 6
## A tile is drawn as four smaller ones while it is nearer than this many times
## its own side. At least 2, or neighbours of different size stop meeting.
@export var split_factor: float = 2.0
## Tiles are made this much before they are needed, m of travel.
@export var prefetch_distance: float = 16.0
## How far the viewer moves between two looks at which tiles are needed, m.
@export var reselect_distance: float = 4.0
## A tile starts to slide onto the next bigger one's surface at this share of
## the distance at which that one may take over, and is done at the whole of it.
@export_range(0.0, 1.0) var morph_start_share: float = 0.89
## Depth of the skirt that hides gaps between tiles, in distances between two
## of the tile's heights.
@export var skirt_spacings: float = 2.0
## Ground further off than this may still be missing when the world is first
## shown, m: at 3 km the haze leaves 2 % of its contrast, too little to see.
@export var clear_distance: float = 3000.0
## How far under the level's own ground tiles that reach across it pass, m.
@export var pad_clearance: float = 0.5

@export_group("Time")
## Spent on new ground in a frame, ms.
@export var budget: float = 2.0
## The same in a browser, where the game has one thread for everything, ms.
@export var web_budget: float = 1.0
## The same while the player cannot see the world, ms: a new world has to
## arrive before anyone gets bored, and nobody sees the frames it costs.
@export var covered_budget: float = 12.0
## Where frames are slow anyway, it is this share of the last one instead, so
## that few of them have to pass before there is something to see.
@export_range(0.0, 0.9) var covered_share: float = 0.5
## Rows of heights worked out between two looks at the clock. More overshoots
## the budget further, fewer spends more of it on looking.
@export var rows_per_step: int = 4


## Time for new ground in one frame, µs. `last_frame` is how long the one before
## it took, s.
func budget_usec(is_covered: bool, last_frame: float) -> int:
	var allowed: float = web_budget if OS.has_feature("web") else budget
	if is_covered:
		allowed = maxf(covered_budget, last_frame * 1000.0 * covered_share)
	return roundi(allowed * 1000.0)
