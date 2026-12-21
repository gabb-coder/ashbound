class_name RailMover
extends Node3D
## Test-only: a target that slides to and fro along a straight rail, so lag
## compensation can be checked against something that moves. The host drives
## it from the tick stamp; clients draw it only from snapshots, which
## exercises their delay, jitter, loss and adaptive view delay.

## How far either side of where it was placed the rail runs, m.
@export var rail_half_length: float = 4.0
## How fast it slides, m/s.
@export var speed: float = 4.0
## The direction of the rail: a unit vector.
@export var axis: Vector3 = Vector3.RIGHT

## The middle of the rail, canonical.
var _middle: Vector3 = Vector3.ZERO

@onready var _motion: ReplicatedMotion = $ReplicatedMotion


func _ready() -> void:
	_middle = WorldOrigin.to_world(global_position)


func _physics_process(_delta: float) -> void:
	if multiplayer.is_server():
		global_position = WorldOrigin.to_local(rail_position(_motion.lag_compensation.stamp()))


## Where the host has it at `time` (session clock, s), canonical: at the
## middle at time 0, then out to one end, back through the middle to the
## other end, and so on at `speed`.
func rail_position(time: float) -> Vector3:
	return _middle + axis * triangle(time * speed, rail_half_length)


## A triangle wave: 0 at `distance` 0, rising to `half_length`, falling to
## −`half_length` and back, every 4 × `half_length` of distance, m.
static func triangle(distance: float, half_length: float) -> float:
	var phase: float = fposmod(distance + half_length, 4.0 * half_length)
	return half_length - absf(phase - 2.0 * half_length)
