class_name GroundWay
extends Resource
## One line along which feet and carts have worn the ground: drawn with two
## ruts, never solid, and no different to walk on.

## Where it runs, canonical x and z, m. Straight from one to the next: bends
## are drawn as they are given here.
@export var points: PackedVector2Array = PackedVector2Array()
## How worn it is at the first point and at the last, 0 (nothing to see) to 1.
@export_range(0.0, 1.0) var wear_start: float = 1.0
@export_range(0.0, 1.0) var wear_end: float = 1.0
## How far it goes on beyond the last point, m, finding its own way over the
## land (GroundWays) and wearing off until it is lost.
@export var wanders_on: float = 0.0
