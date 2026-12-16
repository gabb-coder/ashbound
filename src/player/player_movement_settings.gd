class_name PlayerMovementSettings
extends Resource
## Tuning for on-foot movement. Speeds are in metres per second and
## accelerations in metres per second squared.

@export_group("Ground")
@export var walk_speed: float = 5.0
@export var sprint_speed: float = 8.0
@export var ground_acceleration: float = 60.0
@export var ground_deceleration: float = 50.0

@export_group("Air")
@export var gravity: float = 18.0
@export var jump_velocity: float = 6.5
## How fast the player can steer while airborne.
@export var air_acceleration: float = 10.0
## How fast horizontal speed bleeds off while airborne with no input.
@export var air_deceleration: float = 2.0

@export_group("Jump Assist")
## Seconds after walking off a ledge during which a jump still works.
@export var coyote_time: float = 0.1
## Seconds a jump press is remembered before landing.
@export var jump_buffer_time: float = 0.12
