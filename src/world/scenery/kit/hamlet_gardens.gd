class_name HamletGardens
extends RefCounted
## What grew behind the houses: plots between dry walls with a few old fruit
## trees, the poles beans grew on, a hen house, fences and what has fallen.

## The rows of plots begin this far behind the lane's middle line and end at
## a wall this far, m.
const PLOTS: float = 15.6
const WALL: float = 19.4
## The middles of the plots along the lane, m.
const ALONG: Array[float] = [-13.0, -4.6, 4.6, 13.0]
## From here to there the wall behind them runs, with a way through between.
const WALLS: Array[Vector2] = [Vector2(-16.4, -3.0), Vector2(1.2, 16.4)]
const KINDS: int = 5
## As many trees have died as stand with some twigs left.
const DEAD: float = 0.5


## The plots on one `side` of the lane.
static func behind(place: KitPlace, side: float) -> void:
	for run: Vector2 in WALLS:
		place.field_wall(Vector2(run.x, side * WALL), Vector2(run.y, side * WALL))
	var first: int = place.rng.randi()
	for index: int in ALONG.size():
		plot(place, ALONG[index], side * PLOTS, first + index)
	place.field_wall(Vector2(-8.8, side * 14.2), Vector2(-8.8, side * 18.2))
	place.field_wall(Vector2(8.8, side * 14.2), Vector2(8.8, side * 18.2))


## One of them, its middle at `x` and `z`; -1: any.
static func plot(place: KitPlace, x: float, z: float, number: int = -1) -> void:
	var turn: float = place.rng.randf_range(-8.0, 8.0)
	match posmod(number if number >= 0 else place.rng.randi(), KINDS):
		0:
			tree(place, x - 1.8, z)
			tree(place, x + 1.9, z + 0.6)
		1:
			place.put(&"bean_poles", x, z - 0.8, turn)
			place.put(&"rail_fence", x, z + 1.2, turn)
		2:
			place.put(&"hen_box", x - 1.2, z, turn + 90.0)
			tree(place, x + 1.8, z)
		3:
			place.put(&"hay_rack", x - 1.0, z, turn + 60.0)
			place.put(&"stump", x + 2.0, z + 0.6, turn)
		4:
			tree(place, x - 2.4, z - 0.4)
			place.put(&"trunk_down", x + 0.8, z + 1.0, turn)


## A fruit tree, or what is left of a taller one.
static func tree(place: KitPlace, x: float, z: float) -> void:
	if place.rng.randf() < DEAD:
		place.snag(x, z, place.rng.randf_range(7.0, 10.0))
	else:
		place.put(&"fruit_tree", x, z, place.rng.randf_range(0.0, 360.0))
