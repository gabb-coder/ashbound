class_name PlayerMovementSettings
extends Resource
## Tuning for on-foot movement, in real units: 1 unit is 1 metre. Speeds are
## metres per second (m/s), accelerations metres per second squared (m/s²),
## times seconds and heights metres. Values stay within what a person carrying
## a rifle can do.

@export_group("Speed")
## Walking pace, m/s.
@export var walk_speed: float = 4.0
## Top running speed with a weapon, m/s.
@export var sprint_speed: float = 6.2
## Crouch-walking pace, m/s.
@export var crouch_speed: float = 2.0
## Walking pace with a heavy load in both hands, m/s.
@export var carry_speed: float = 3.0
## Share of the forward speed kept when moving straight backwards.
@export_range(0.0, 1.0) var backward_speed_scale: float = 0.7
## Share of the forward speed kept when moving straight sideways.
@export_range(0.0, 1.0) var strafe_speed_scale: float = 0.85
## Share of speed kept while fully aimed down the sights.
@export_range(0.0, 1.0) var aim_speed_scale: float = 0.6
## How much of the movement input must point forward to sprint: 1 is
## straight ahead only, 0 allows pure strafing.
@export_range(0.0, 1.0) var sprint_min_forward_share: float = 0.5

@export_group("Ground")
## Push-off from a standstill, m/s².
@export var acceleration: float = 18.0
## Acceleration left when nearly at walking pace, m/s². Lower than
## `acceleration`, so speed builds fast and then settles.
@export var acceleration_at_speed: float = 6.0
## Acceleration from walking pace up to a sprint, m/s².
@export var sprint_acceleration: float = 3.5
## Slowing down with feet planted, m/s². Also sheds speed before a reversal.
@export var braking: float = 14.0
## How fast sideways momentum is shed when changing direction, m/s².
@export var turn_grip: float = 20.0
## Share of speed lost climbing straight up a slope, per unit of slope sine.
@export var uphill_penalty: float = 0.9
## Share of speed gained going straight down a slope, per unit of slope sine.
@export var downhill_bonus: float = 0.2
## Steepest slope that counts as ground, degrees. Keep the body's
## `floor_max_angle` equal to it.
@export_range(0.0, 89.0, 0.1, "degrees") var max_floor_angle_degrees: float = 42.0
## Tallest ledge walked over without jumping, m.
@export var max_step_height: float = 0.35

@export_group("Steep Ground")
## Ground steeper than `max_floor_angle_degrees` is slid down, not stood on,
## up to this steepness, degrees. Anything steeper is a wall.
@export_range(0.0, 89.0, 0.1, "degrees") var steepest_slide_angle_degrees: float = 75.0
## Friction of a body on such a face, as a share of its weight on it. Below
## the tangent of `max_floor_angle_degrees`, or it would stop on the face.
@export var steep_friction: float = 0.7
## The speed a long slide down a face settles at, m/s along the face.
@export var steep_slide_speed: float = 7.0
## Most a body that lands on a face faster than that is slowed by, m/s².
@export var steep_slide_braking: float = 12.0
## How long a body is on a face before it goes down into a slide, and off it
## before it gets up, s, so that a bump does neither.
@export var steep_slide_seconds: float = 0.15

@export_group("Wedged")
## A body that has got nowhere for this long though it falls, or tries to
## move, may be held between solids, s.
@export var wedge_seconds: float = 0.25
## It gets nowhere on a step that takes it less than this share of the way it
## was to go. A body that falls freely goes all of it.
@export_range(0.0, 1.0) var wedge_least_share: float = 0.5
## How fast one that is held fast works itself loose, m/s.
@export var wedge_ease_speed: float = 0.5
## How far up it can climb to get loose, where there is no room beside it, m.
@export var wedge_climb_height: float = 1.0

@export_group("Air")
## Gravity, m/s².
@export var gravity: float = 9.81
## How high the feet rise in a standing jump, m.
@export var jump_height: float = 0.5
## Steering while airborne, m/s². Small: there is nothing to push against.
@export var air_acceleration: float = 2.5
## Fastest speed air steering alone can build, m/s.
@export var air_steer_speed: float = 2.0
## Share of horizontal speed lost to air per second.
@export var air_drag: float = 0.4
## Landing slower than this costs no speed, m/s.
@export var soft_landing_speed: float = 2.5
## Landing at or above this costs the full `landing_speed_loss`, m/s.
@export var hard_landing_speed: float = 6.0
## Share of horizontal speed lost on a hard landing.
@export_range(0.0, 1.0) var landing_speed_loss: float = 0.5

@export_group("Jump Assist")
## Seconds after walking off a ledge during which a jump still works.
@export var coyote_time: float = 0.1
## Seconds a jump press is remembered before landing.
@export var jump_buffer_time: float = 0.12

@export_group("Stance")
## Collider height standing, m.
@export var stand_height: float = 1.8
## Collider height crouched or sliding, m.
@export var crouch_height: float = 1.1
## Eye height above the feet standing, m.
@export var stand_eye_height: float = 1.62
## Eye height above the feet crouched or sliding, m.
@export var crouch_eye_height: float = 0.98
## Seconds to go from standing to crouched, or back.
@export var crouch_seconds: float = 0.28

@export_group("Downed")
## Collider height of a downed body, propped on its arms, m.
@export var downed_height: float = 0.6
## Eye height above the feet of a downed body, m.
@export var downed_eye_height: float = 0.45
## Seconds to go down, or to get back up to a crouch.
@export var downed_seconds: float = 0.6
## Fastest a downed body drags itself along, m/s.
@export var crawl_speed: float = 0.6

@export_group("Slide")
## Slowest sprint that can drop into a slide, m/s.
@export var slide_min_speed: float = 5.2
## Speed lost to the ground while sliding on the flat, m/s².
@export var slide_friction: float = 4.5
## A slide ends below this speed, m/s.
@export var slide_end_speed: float = 2.2
## Longest a slide lasts, seconds.
@export var slide_max_seconds: float = 1.2
## Seconds after a slide before another can start.
@export var slide_cooldown: float = 0.6
## Sideways steering while sliding, m/s².
@export var slide_steer: float = 2.0

@export_group("Vault")
## Lowest obstacle worth vaulting, m. Anything lower is stepped or jumped.
@export var vault_min_height: float = 0.45
## Tallest obstacle that can be vaulted, m.
@export var vault_max_height: float = 1.25
## How far ahead of the body an obstacle can be and still be vaulted, m.
@export var vault_reach: float = 0.7
## Climbing speed while vaulting, m/s.
@export var vault_rise_speed: float = 2.6
## Speed carried over the top, m/s.
@export var vault_forward_speed: float = 2.6
## How quickly the body picks up the vault's motion, m/s².
@export var vault_acceleration: float = 20.0
## Height the feet clear the ledge by, m.
@export var vault_clearance: float = 0.04
## Distance moved over the top before control returns, m.
@export var vault_forward_distance: float = 0.8
## A vault that takes longer than this is abandoned, seconds.
@export var vault_max_seconds: float = 1.5

@export_group("Stride")
## Length of one step at a standstill, m.
@export var stride_base_length: float = 0.6
## Extra step length per m/s of speed, m.
@export var stride_length_per_speed: float = 0.2


## Take-off speed that reaches `jump_height`, m/s.
func get_jump_speed() -> float:
	return sqrt(2.0 * gravity * jump_height)


## Fastest a body that makes for `speed` on the flat goes across any ground it
## can stand on, m/s: straight down the steepest.
func get_top_ground_speed(speed: float) -> float:
	return speed * (1.0 + downhill_bonus * sin(deg_to_rad(max_floor_angle_degrees)))


## Share of its speed a body loses that meets the ground at `landing_speed`
## m/s.
func get_landing_loss(landing_speed: float) -> float:
	return landing_speed_loss * smoothstep(soft_landing_speed, hard_landing_speed, landing_speed)


## Smallest upward component a ground normal can have.
func get_min_floor_normal_y() -> float:
	return cos(deg_to_rad(max_floor_angle_degrees))


## Smallest upward component of the normal of a face that is slid down.
func get_min_face_normal_y() -> float:
	return cos(deg_to_rad(steepest_slide_angle_degrees))
