class_name SpreadSettings
extends Resource
## How steadily a weapon is held. Each value is the half-angle of the cone
## shots scatter within, in degrees, unless it says otherwise.

@export_group("Held still")
## Fired from the hip, standing still.
@export var hip_degrees: float = 1.4
## Fired with the sights at the eye, standing still.
@export var aimed_degrees: float = 0.08
## Share of the spread kept when fully crouched (0 to 1).
@export_range(0.0, 1.0) var crouch_scale: float = 0.7

@export_group("Moving")
## Added per m/s of ground speed.
@export var move_degrees_per_speed: float = 0.35
## Speed above which moving faster adds nothing more, m/s.
@export var move_speed_limit: float = 6.5
## Share of the movement penalty kept when fully aimed (0 to 1).
@export_range(0.0, 1.0) var aimed_move_share: float = 0.35
## Added while off the ground.
@export var airborne_degrees: float = 3.0

@export_group("Sustained fire")
## Added by each shot.
@export var per_shot_degrees: float = 0.22
## Most that sustained fire can add.
@export var sustained_limit_degrees: float = 1.6
## How fast the weapon steadies again once firing stops, degrees per second.
@export var recovery_degrees_per_second: float = 5.0
## Share of the sustained-fire penalty kept when fully aimed (0 to 1).
@export_range(0.0, 1.0) var aimed_sustained_share: float = 0.3
