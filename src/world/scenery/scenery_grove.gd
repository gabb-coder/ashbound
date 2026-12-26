class_name SceneryGrove
extends Resource
## Trees, or anything else of the scatter, that somebody has put down by the
## dozen: a comb of burnt trees on a ridge, a shelter belt. Which of them
## stands where in it is chance, the same on every peer.
##
## Being put there by hand it may stand where chance alone may put nothing.

@export var figures: Array[StringName] = []
@export var count: int = 10
## Its middle (canonical x and z), half its length and half its width, m.
@export var middle: Vector2 = Vector2.ZERO
@export var half: Vector2 = Vector2(20.0, 5.0)
## Turned about the upright, degrees; as SceneryEntry.yaw_deg.
@export_range(-360.0, 360.0) var yaw_deg: float = 0.0
@export_range(1, 5) var smallest: int = 1
@export_range(1, 5) var largest: int = 5
## No two of them stand nearer to each other than this, m.
@export var apart: float = 2.6
