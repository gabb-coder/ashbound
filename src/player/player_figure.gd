class_name PlayerFigure
extends Node3D
## A player's body as other players see it. The pose is rebuilt every frame
## from what the body is doing (MovementState): the hips drop and the back
## leans with the crouch, the feet step with the stride, and the hands stay
## on the weapon wherever it is held. A downed body goes to the ground as its
## stance does: back pitched forward, legs trailing (dragged, not stepping),
## propped on the support hand while the trigger hand keeps the weapon.
##
## A blow the host reports rocks the back away from it and it springs back
## (`flinch`). Nothing here runs on a clock of its own, and nothing here
## affects play.

const LEFT: float = -1.0
const RIGHT: float = 1.0
## A critically damped spring kicked from rest peaks at its kick over
## (frequency * E): kicks are scaled by that to peak where asked.
const E: float = 2.718281828459045

@export var settings: FigurePoseSettings

var _state: MovementState
## The node at the player's eyes: its height and pitch place the head.
var _eyes: Node3D
## What the right and left hands hold, or empty.
var _holds: Array[Node3D] = []
## How far the hands have got from what they last held to that, 0 to 1, and
## where each of them (left, right) was then, in the figure's own space.
var _regrip: float = 1.0
var _hands_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hands_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _slide: float = 0.0
var _air: float = 0.0
var _sprint: float = 0.0
## 0 up to 1 down, straight from the stance (already eased at a fixed rate).
var _downed: float = 0.0
## The rock back (radians, positive leaning back) and sideways (radians,
## positive to the left) from blows.
var _hurt_lean: DampedSpring = DampedSpring.new()
var _hurt_roll: DampedSpring = DampedSpring.new()

@onready var _pelvis: Node3D = $Pelvis
@onready var _spine: Node3D = $Pelvis/Spine
@onready var _head: Node3D = $Pelvis/Spine/Head
@onready var _thighs: Array[Node3D] = [$ThighLeft, $ThighRight]
@onready var _shins: Array[Node3D] = [$ShinLeft, $ShinRight]
@onready var _feet: Array[Node3D] = [$FootLeft, $FootRight]
@onready var _upper_arms: Array[Node3D] = [$UpperArmLeft, $UpperArmRight]
@onready var _forearms: Array[Node3D] = [$ForearmLeft, $ForearmRight]


func _ready() -> void:
	set_process(false)


## Starts posing the body from `state`. `eyes` is the node at the player's
## eye; `holds` is where the trigger hand and the supporting hand grip.
func follow(state: MovementState, eyes: Node3D, holds: Array[Node3D]) -> void:
	_state = state
	_eyes = eyes
	_holds = holds
	set_process(true)


## The hands let go of what they hold and reach for `holds`: the right hand's
## grip, then the left's.
func hold(holds: Array[Node3D]) -> void:
	_holds = holds
	_hands_from = _hands_at.duplicate()
	_regrip = 0.0


## What things on the back or against the chest go with.
func get_back() -> Node3D:
	return _spine


## For the player's own body, which they never see.
func hide_and_stop() -> void:
	visible = false
	set_process(false)


## Rocks the back away from a blow of `strength` 0 to 1. `away` points from
## the blow toward the body, in the figure's own space (-Z ahead).
func flinch(strength: float, away: Vector3) -> void:
	var flat: Vector3 = Vector3(away.x, 0.0, away.z)
	if strength <= 0.0 or flat.is_zero_approx():
		return
	flat = flat.normalized()
	var impulse: float = clampf(strength, 0.0, 1.0) * settings.hurt_frequency * E
	_hurt_lean.push(flat.z * deg_to_rad(settings.hurt_lean_degrees) * impulse)
	_hurt_roll.push(-flat.x * deg_to_rad(settings.hurt_roll_degrees) * impulse)


## Height of the centre of the pelvis above the feet, in metres.
func get_pelvis_height() -> float:
	return _pelvis.position.y


## Where a foot's ankle is, relative to the player's feet. `side` is LEFT
## or RIGHT.
func get_foot_position(side: float) -> Vector3:
	return _feet[_index(side)].position


func _process(delta: float) -> void:
	var blend: float = 1.0 - exp(-settings.pose_rate * delta)
	var sliding: bool = _state.stance == PlayerStance.Kind.SLIDE
	_slide = lerpf(_slide, 1.0 if sliding else 0.0, blend)
	_air = lerpf(_air, 0.0 if _state.on_floor else 1.0, blend)
	_sprint = lerpf(_sprint, _state.sprint_share, blend)
	_downed = _state.downed_amount
	_hurt_lean.frequency = settings.hurt_frequency
	_hurt_roll.frequency = settings.hurt_frequency
	var rocked: Vector2 = Vector2(_hurt_lean.step(delta), _hurt_roll.step(delta))

	var velocity: Vector3 = global_basis.inverse() * _state.velocity
	velocity.y = 0.0
	var speed: float = velocity.length()
	var stride: float = (
		clampf(speed / settings.full_stride_speed, 0.0, 1.0) * (1.0 - _air) * (1.0 - _slide)
		* (1.0 - _downed)
	)
	_pose_trunk(stride, rocked)
	var travel: Vector3 = velocity / speed if speed > 0.001 else Vector3.FORWARD
	_pose_leg(LEFT, travel, stride, _state.stride_phase)
	_pose_leg(RIGHT, travel, stride, _state.stride_phase + PI)
	_regrip = minf(_regrip + delta / settings.regrip_seconds, 1.0)
	_pose_arm(RIGHT, 0)
	_pose_arm(LEFT, 1)


## Hips, back and head. The head ends up at the eye height the stance gives,
## so the body always matches where the player looks and shoots from.
## `rocked` is the flinch from blows: x back, y to the left, radians.
func _pose_trunk(stride: float, rocked: Vector2) -> void:
	var crouch: float = _state.crouch_amount
	var upright_lean: float = (
		settings.crouch_lean_degrees * crouch * (1.0 - _slide)
		+ settings.sprint_lean_degrees * _sprint * (1.0 - _slide)
		- settings.slide_lean_degrees * _slide
	)
	var lean: float = deg_to_rad(
		lerpf(upright_lean, settings.downed_torso_pitch_degrees, _downed)
	) - rocked.x
	var back: float = settings.pelvis_to_eye - settings.spine_base
	var bob: float = StrideBob.vertical(_state.stride_phase) * settings.pelvis_bob * stride
	_pelvis.position = Vector3(
		0.0,
		_eyes.position.y - settings.spine_base - back * cos(lean) + minf(bob, 0.0),
		back * sin(lean),
	)
	var pitch: float = _eyes.rotation.x
	_spine.rotation.x = -lean + pitch * settings.pitch_spine_share
	_spine.rotation.z = rocked.y
	_head.rotation.x = lean + pitch * (1.0 - settings.pitch_spine_share)
	_head.rotation.z = -rocked.y


func _pose_leg(side: float, travel: Vector3, stride: float, phase: float) -> void:
	var index: int = _index(side)
	var hip: Vector3 = _pelvis.position + Vector3(
		side * settings.hip_half_width, -settings.hip_drop, 0.0
	)
	var swing: float = settings.max_swing * stride
	var lift: float = (
		maxf(-sin(phase), 0.0) * settings.foot_lift * stride
		* (1.0 + settings.sprint_lift_scale * _sprint)
	)
	var foot: Vector3 = Vector3(side * settings.hip_half_width, settings.ankle_height, 0.0)
	foot.z += side * settings.crouch_foot_split * _state.crouch_amount * (1.0 - _slide)
	foot.z += (_pelvis.position.z - settings.slide_foot_reach) * _slide
	foot.z = lerpf(foot.z, _pelvis.position.z + settings.downed_foot_trail, _downed)
	foot += travel * cos(phase) * swing
	foot.y += lift + settings.air_tuck * _air

	var thigh: float = settings.thigh_length
	var shin: float = settings.shin_length
	# Knees forward when up, toward the ground when down.
	var pole: Vector3 = Vector3.FORWARD.lerp(Vector3.DOWN, _downed)
	var ankle: Vector3 = TwoBoneIk.reach(hip, foot, thigh, shin)
	var knee: Vector3 = TwoBoneIk.solve(hip, foot, thigh, shin, pole)
	_thighs[index].transform = TwoBoneIk.segment(hip, knee, Vector3.FORWARD)
	_shins[index].transform = TwoBoneIk.segment(knee, ankle, Vector3.FORWARD)
	_feet[index].position = ankle


## `hold` picks which grip this hand takes: 0 the trigger, 1 the support.
func _pose_arm(side: float, hold: int) -> void:
	var index: int = _index(side)
	var shoulder: Vector3 = _pelvis.transform * (_spine.transform * Vector3(
		side * settings.shoulder_half_width, settings.shoulder_height, 0.0
	))
	var hand: Vector3 = shoulder + settings.idle_hand_offset * Vector3(side, 1.0, 1.0)
	if hold < _holds.size() and _holds[hold] != null:
		hand = global_transform.affine_inverse() * _holds[hold].global_position
	if _regrip < 1.0:
		hand = _hands_from[index].lerp(hand, smoothstep(0.0, 1.0, _regrip))
	_hands_at[index] = hand
	# Down, the support hand is planted on the ground ahead of its shoulder,
	# the wrist as high off the ground as an ankle; the trigger hand stays on
	# the weapon, which is lowered.
	if hold == 1:
		var planted: Vector3 = Vector3(
			shoulder.x, settings.ankle_height, shoulder.z - settings.downed_arm_reach
		)
		hand = hand.lerp(planted, _downed)
	var upper: float = settings.upper_arm_length
	var lower: float = settings.forearm_length
	var pole: Vector3 = settings.elbow_direction * Vector3(side, 1.0, 1.0)
	var wrist: Vector3 = TwoBoneIk.reach(shoulder, hand, upper, lower)
	var elbow: Vector3 = TwoBoneIk.solve(shoulder, hand, upper, lower, pole)
	_upper_arms[index].transform = TwoBoneIk.segment(shoulder, elbow, Vector3.FORWARD)
	_forearms[index].transform = TwoBoneIk.segment(elbow, wrist, Vector3.UP)


func _index(side: float) -> int:
	return 0 if side < 0.0 else 1
