class_name FigurePoseSettings
extends Resource
## How a player's body is posed when seen from outside: its proportions, and
## how far it leans, steps and tucks for each kind of movement. Lengths are
## in metres, angles in degrees, rates in 1/second.

@export_group("Proportions")
## Half the distance between the two hip joints.
@export var hip_half_width: float = 0.13
## How far the hip joints sit below the centre of the pelvis.
@export var hip_drop: float = 0.03
@export var thigh_length: float = 0.405
@export var shin_length: float = 0.405
## Height of the ankle above the sole.
@export var ankle_height: float = 0.07
## From the centre of the pelvis up to the eyes, standing straight.
@export var pelvis_to_eye: float = 0.72
## From the centre of the pelvis up to where the back bends.
@export var spine_base: float = 0.05
## Half the distance between the two shoulder joints.
@export var shoulder_half_width: float = 0.24
## Height of the shoulder joints above where the back bends.
@export var shoulder_height: float = 0.47
@export var upper_arm_length: float = 0.3
@export var forearm_length: float = 0.3

@export_group("Lean")
## Forward lean of the back when fully crouched.
@export var crouch_lean_degrees: float = 24.0
## Forward lean of the back at full sprint.
@export var sprint_lean_degrees: float = 10.0
## Backward lean of the back while sliding.
@export var slide_lean_degrees: float = 28.0
## Share of the look pitch the back takes; the head takes the rest.
@export_range(0.0, 1.0) var pitch_spine_share: float = 0.3

@export_group("Stride")
## How far a foot goes ahead of and behind the hips at full stride.
@export var max_swing: float = 0.27
## How high a foot lifts on its way forward, at a walk.
@export var foot_lift: float = 0.1
## Extra foot lift at full sprint, as a multiple of the walking lift.
@export var sprint_lift_scale: float = 1.2
## Speed in m/s at which the stride reaches full size; slower steps are
## smaller.
@export var full_stride_speed: float = 1.5
## How far the pelvis drops as each foot lands, at full stride.
@export var pelvis_bob: float = 0.04

@export_group("Stance")
## How far one foot sits ahead and the other behind when crouched.
@export var crouch_foot_split: float = 0.12
## How far the feet reach ahead of the hips in a slide.
@export var slide_foot_reach: float = 0.45
## How far the feet draw up while in the air.
@export var air_tuck: float = 0.1
## How quickly the pose eases between sliding, airborne and running.
@export var pose_rate: float = 12.0

@export_group("Downed")
## Forward pitch of the back when down on the ground, propped on the arms:
## 90 would be lying flat. The hips settle where this and the downed eye
## height put them.
@export var downed_torso_pitch_degrees: float = 70.0
## How far ahead of the shoulders the hands are planted when down.
@export var downed_arm_reach: float = 0.35
## How far behind the hips the feet lie when down; a little under the leg's
## full length, so the knees rest just off the ground.
@export var downed_foot_trail: float = 0.8

@export_group("Hurt")
## How far a blow at full strength (PlayerHealthSettings.hurt_share 1) rocks
## the back away from where it came from, degrees: back for a blow from
## ahead, forward from behind.
@export var hurt_lean_degrees: float = 6.0
## The same sideways, for a blow from the side, degrees.
@export var hurt_roll_degrees: float = 4.0
## Stiffness of the recovery, radians per second (critically damped: the
## rock peaks 1 / hurt_frequency seconds after the blow, then settles).
@export var hurt_frequency: float = 12.0

@export_group("Arms")
## Where the hands rest relative to the shoulders with nothing to hold.
@export var idle_hand_offset: Vector3 = Vector3(0.04, -0.55, -0.08)
## How long the hands take from one thing they hold to another, s.
@export var regrip_seconds: float = 0.35
## The way the right elbow points as the arm bends: down and out from the
## body. Mirrored for the left arm.
@export var elbow_direction: Vector3 = Vector3(0.7, -1.0, 0.2)
