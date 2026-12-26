class_name GustSettings
extends Resource
## How the wind blows over the open land: one gust after another, each with
## its own strength, going by from the west (Gusts).

## Which way it blows across the ground (x, z), as the drifts lie.
@export var toward: Vector2 = Vector2(0.97, 0.24)
## How fast a gust goes over the land, m/s.
@export var front_speed: float = 11.0
## There is one gust in every stretch of so many seconds, s.
@export var every: float = 15.0
## How long one takes to come and to go, s, and how long it blows between
## the two at the least and at the most. All of it fits into `every`.
@export var comes_in: float = 1.8
@export var goes_in: float = 4.2
@export var least_blow: float = 1.0
@export var most_blow: float = 5.0

@export_group("Strength")
## How hard it blows between two gusts, and in the weakest, 0 to 1.
@export_range(0.0, 1.0) var lull: float = 0.12
@export_range(0.0, 1.0) var weakest: float = 0.35
## A gust is weaker by up to this share beside its middle, and it is so far
## from one middle to the next, m.
@export_range(0.0, 1.0) var ragged: float = 0.35
@export var streak_width: float = 170.0
