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

@export_group("Time")
## Spent on new ground in a frame, ms.
@export var budget: float = 2.0
## The same in a browser, where the game has one thread for everything, ms.
@export var web_budget: float = 1.0
## The same while the player cannot see the world, ms: a new world has to
## arrive before anyone gets bored, and nobody sees the frames it costs.
@export var covered_budget: float = 12.0
## Rows of heights worked out between two looks at the clock. More overshoots
## the budget further, fewer spends more of it on looking.
@export var rows_per_step: int = 4


## Time for new ground in one frame, µs.
func budget_usec(is_covered: bool) -> int:
	var allowed: float = web_budget if OS.has_feature("web") else budget
	return roundi((covered_budget if is_covered else allowed) * 1000.0)
