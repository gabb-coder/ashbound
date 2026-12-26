class_name BuildingOpening
extends Resource
## A way through one wall of a building (BuildingSpec): a door, a window, or
## where the wall has come down.

## The side of the building it is in: -z, +x, +z, -x.
enum Wall { NORTH, EAST, SOUTH, WEST }
enum State {
	WHOLE,  ## Built so, with a lintel over it if the wall goes on above.
	BROKEN,  ## Torn out of the wall: ragged edges, stones at its foot.
	FALLEN,  ## The wall is down here to `sill`; nothing is left above.
}

@export var side: Wall = Wall.NORTH
## Where it begins and ends along the side, from that side's west or north
## end, m.
@export var from: float = 0.0
@export var to: float = 1.0
## How high its lower and its upper edge are, m. An upper edge above the wall:
## open to the sky.
@export var sill: float = 0.0
@export var head: float = 2.1
@export var state: State = State.WHOLE
