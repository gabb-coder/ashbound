class_name AirSettings
extends Resource
## What the wind moves, how near, and where it must not.

@export var gusts: GustSettings
@export var rules: Array[AirRule] = []

@export_group("Reach")
## Things move while the eye is nearer than this, m; in a browser less far.
@export var moves_to: float = 80.0
@export var web_moves_to: float = 60.0
## Seen this much further than the place they belong to, m: that goes by its
## own middle, and nothing may be missing in between.
@export var outlasts: float = 48.0
## How often it is looked which are, s.
@export var look_every: float = 0.5

@export_group("Quiet places")
## Where nothing may move or sound: canonical x and z of the middle, and how
## far round it, m. The story listens there.
@export var quiet_places: Array[Vector3] = []

@export_group("Sound")
## What is further from the eye than this keeps quiet, m, so that something
## nobody would hear does not take the turn of something near.
@export var heard_to: float = 45.0
## No more than one sound of all of them in so long, s.
@export var least_gap: float = 6.0
## A sound that is late by more than this is left out, s: the window was
## hidden.
@export var longest_frame: float = 0.25


func reach(in_browser: bool) -> float:
	return web_moves_to if in_browser else moves_to


## Whether the story wants `place` (canonical x and z) still.
func is_quiet(place: Vector2) -> bool:
	return quiet_places.any(func(quiet: Vector3) -> bool:
		return place.distance_to(Vector2(quiet.x, quiet.y)) <= quiet.z)
