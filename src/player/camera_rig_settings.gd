class_name CameraRigSettings
extends Resource
## Tuning for the first-person camera. Distances are metres, angles degrees,
## speeds metres per second. Every layer here is cosmetic: none of it moves
## where shots go.

## Scales every cosmetic layer below, from 1 (full) down to 0 (a still
## camera). Smoothing between physics steps and aim zoom are not cosmetic and
## are unaffected.
@export_range(0.0, 1.0) var camera_motion: float = 1.0

@export_group("View")
## Vertical field of view at rest, degrees.
@export var base_fov: float = 75.0
## Field of view added at full sprint, degrees.
@export var sprint_fov: float = 4.0
## How fast the sprint field of view eases in and out, per second.
@export var fov_rate: float = 6.0

@export_group("Stride bob")
## Up-and-down travel of the bob per m/s of speed, m.
@export var bob_height_per_speed: float = 0.003
## Side-to-side travel of the bob per m/s of speed, m.
@export var bob_side_per_speed: float = 0.002
## Roll of the bob per m/s of speed, degrees.
@export var bob_roll_per_speed: float = 0.07
## Share of the bob kept when fully aimed.
@export_range(0.0, 1.0) var bob_aim_scale: float = 0.25
## How fast the bob fades in and out when leaving or touching the ground,
## per second.
@export var bob_blend_rate: float = 10.0

@export_group("Landing")
## Downward shove on the camera per m/s of landing speed, m/s.
@export var landing_push_per_speed: float = 0.75
## Landing speeds above this push no harder, m/s.
@export var landing_speed_cap: float = 9.0
## Stiffness of the recovery from a landing, radians per second.
@export var landing_frequency: float = 14.0

@export_group("Lean")
## Roll into a sideways move per m/s of sideways speed, degrees.
@export var strafe_roll_per_speed: float = 0.4
## How fast the lean follows, per second.
@export var strafe_roll_rate: float = 8.0

@export_group("Ground")
## How fast the eye follows changes in the ground's height while the body is
## standing on it, per second. Steps and kerbs become a short glide; a steady
## slope just sets the eye a little behind.
@export var ground_follow_rate: float = 16.0
## Most the eye can trail the body's height, m.
@export var ground_follow_limit: float = 0.4
## A move longer than this in one physics step is a teleport: the camera
## goes with it at once, m.
@export var teleport_distance: float = 3.0

@export_group("Shake")
## How far a full shake throws the camera sideways and up and down, m. It
## never turns the view up, down or sideways, so the crosshair stays true.
@export var shake_offset: float = 0.015
## How far a full shake rolls the camera, degrees.
@export var shake_roll_degrees: float = 1.2
## Rattles per second.
@export var shake_frequency: float = 16.0
## Share of a full shake that drains away per second.
@export var shake_decay: float = 4.0
## Shake from a round striking right at the camera, as a share of a full
## shake (0 to 1). It falls away to nothing at impact_shake_range.
@export_range(0.0, 1.0) var impact_shake: float = 0.6
## Rounds striking further away than this do not shake the camera, m.
@export var impact_shake_range: float = 5.0

@export_group("Hurt")
## Stiffness of the head's recovery from a blow, radians per second
## (critically damped: it peaks 1 / hurt_frequency seconds after the blow).
@export var hurt_frequency: float = 14.0
## How far a full blow (PlayerHealthSettings.hurt_full_damage) from straight
## ahead lifts the camera, or one from behind drops it, m. A lift, not a
## tip: the view never turns off the line shots go.
@export var hurt_max_lift: float = 0.04
## How far a full blow from the side rolls the view, degrees.
@export var hurt_max_roll_degrees: float = 2.0
## How far a full blow pushes the camera away from it, m.
@export var hurt_max_offset: float = 0.03
