class_name ViewmodelSettings
extends Resource
## Tuning for how the held weapon moves in first person. Distances are
## metres, angles degrees, speeds metres per second. All of it is cosmetic.

@export_group("Sway")
## How far the model lags, per radian the view turned this frame.
@export var sway_strength: float = 0.55
## Most the model can lag behind a turn, degrees.
@export var sway_limit_degrees: float = 4.0
## How fast the lag recovers, per second.
@export var sway_recover_rate: float = 9.0

@export_group("Stride bob")
## Up-and-down travel per m/s of speed, m.
@export var bob_height_per_speed: float = 0.003
## Side-to-side travel per m/s of speed, m.
@export var bob_side_per_speed: float = 0.002
## How far behind the body's stride the weapon bobs, radians of stride phase.
## The arms follow the legs, they do not lead them.
@export var bob_phase_lag: float = 0.5
## How fast the bob fades in and out when leaving or touching the ground,
## per second.
@export var bob_blend_rate: float = 10.0

@export_group("Inertia")
## How far the weapon trails behind the body's movement per m/s, m.
@export var lag_per_speed: float = 0.0025
## Most the weapon can trail on any axis, m.
@export var lag_limit: float = 0.03
## Stiffness of the arms catching up, radians per second.
@export var lag_frequency: float = 12.0
## Downward shove on the weapon per m/s of landing speed, m/s.
@export var landing_push_per_speed: float = 0.2

@export_group("Kick")
## How far a shot pushes the model back, m.
@export var kick_back: float = 0.05
## How far a shot tips the muzzle up, degrees.
@export var kick_up_degrees: float = 3.0
## How fast the kick recovers, per second.
@export var kick_recover_rate: float = 16.0

@export_group("Reload")
## How far the model drops during a reload, m.
@export var reload_drop: float = 0.12
## How far the muzzle tips down during a reload, degrees.
@export var reload_tilt_degrees: float = 32.0
## How fast the reload pose blends in and out, per second.
@export var reload_blend_rate: float = 9.0

@export_group("Lowered")
## Where the weapon moves to when lowered for a sprint or climb, m.
@export var lowered_offset: Vector3 = Vector3(-0.07, -0.07, 0.05)
## How the weapon turns when lowered, degrees: pitch, yaw, roll.
@export var lowered_rotation_degrees: Vector3 = Vector3(-16.0, 30.0, 14.0)

@export_group("Aim")
## Distance from the eye to the sight when aimed, m.
@export var aim_eye_relief: float = 0.26
## Share of sway, bob, inertia and kick kept when fully aimed.
@export_range(0.0, 1.0) var aim_motion_scale: float = 0.25
