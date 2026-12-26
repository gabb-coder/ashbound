class_name SceneryGroup
extends Resource
## A few things of the scatter that belong together, for land that would be
## bare without: a trunk with its roots, the end of a wall. Its own x is
## turned at random, or as the wind blows.

@export var figures: Array[StringName] = []
## Of each figure in turn its size, 1 to ScatterKit.SIZES.
@export var sizes: PackedInt32Array = PackedInt32Array()
## Where each stands (x and z, m) and how it is turned to its left (y,
## degrees).
@export var places: PackedVector3Array = PackedVector3Array()
## How often it comes beside the others.
@export var weight: float = 1.0
## Whether it lies the way the wind has thrown it, its x downwind.
@export var is_blown_over: bool = false
## Whether something in it could be taken for somebody standing there.
@export var is_upright: bool = false
## Not on ground steeper than this, degrees.
@export_range(0.0, 90.0) var steepest: float = 30.0


## How far it reaches from its middle, m.
func radius() -> float:
	var reach: float = 0.0
	for index: int in figures.size():
		var off: float = Vector2(places[index].x, places[index].z).length()
		reach = maxf(reach, off + ScatterStand.reach_of(figures[index], sizes[index]))
	return reach


## How high its highest thing is, m.
func height() -> float:
	var top: float = 0.0
	for index: int in figures.size():
		top = maxf(top, ScatterStand.top_of(figures[index], sizes[index]))
	return top
