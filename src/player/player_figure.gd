class_name PlayerFigure
extends Node3D
## A player's body as other players see it. The pose is rebuilt every frame
## from what the body is doing (MovementState): the hips drop and the back
## leans with the crouch, the feet step with the stride, and the hands stay
## on the weapon wherever it is held.
##
## Nothing here runs on a clock of its own, and nothing here affects play.

const LEFT: float = -1.0
const RIGHT: float = 1.0

@export var settings: FigurePoseSettings

var _state: MovementState
## The node at the player's eyes: its height and pitch place the head.
var _eyes: Node3D
## What the right and left hands hold, or empty.
var _holds: Array[Node3D] = []
var _slide: float = 0.0
var _air: float = 0.0
var _sprint: float = 0.0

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


## For the player's own body, which they never see.
func hide_and_stop() -> void:
	visible = false
	set_process(false)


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

	var velocity: Vector3 = global_basis.inverse() * _state.velocity
	velocity.y = 0.0
	var speed: float = velocity.length()
	var stride: float = (
		clampf(speed / settings.full_stride_speed, 0.0, 1.0) * (1.0 - _air) * (1.0 - _slide)
	)
	_pose_trunk(stride)
	var travel: Vector3 = velocity / speed if speed > 0.001 else Vector3.FORWARD
	_pose_leg(LEFT, travel, stride, _state.stride_phase)
	_pose_leg(RIGHT, travel, stride, _state.stride_phase + PI)
	_pose_arm(RIGHT, 0)
	_pose_arm(LEFT, 1)


## Hips, back and head. The head ends up at the eye height the stance gives,
## so the body always matches where the player looks and shoots from.
func _pose_trunk(stride: float) -> void:
	var crouch: float = _state.crouch_amount
	var lean: float = deg_to_rad(
		settings.crouch_lean_degrees * crouch * (1.0 - _slide)
		+ settings.sprint_lean_degrees * _sprint * (1.0 - _slide)
		- settings.slide_lean_degrees * _slide
	)
	var back: float = settings.pelvis_to_eye - settings.spine_base
	var bob: float = StrideBob.vertical(_state.stride_phase) * settings.pelvis_bob * stride
	_pelvis.position = Vector3(
		0.0,
		_eyes.position.y - settings.spine_base - back * cos(lean) + minf(bob, 0.0),
		back * sin(lean),
	)
	var pitch: float = _eyes.rotation.x
	_spine.rotation.x = -lean + pitch * settings.pitch_spine_share
	_head.rotation.x = lean + pitch * (1.0 - settings.pitch_spine_share)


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
	foot += travel * cos(phase) * swing
	foot.y += lift + settings.air_tuck * _air
	foot.z += side * settings.crouch_foot_split * _state.crouch_amount * (1.0 - _slide)
	foot.z += (_pelvis.position.z - settings.slide_foot_reach) * _slide

	var thigh: float = settings.thigh_length
	var shin: float = settings.shin_length
	var ankle: Vector3 = TwoBoneIk.reach(hip, foot, thigh, shin)
	var knee: Vector3 = TwoBoneIk.solve(hip, foot, thigh, shin, Vector3.FORWARD)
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
	var upper: float = settings.upper_arm_length
	var lower: float = settings.forearm_length
	var pole: Vector3 = settings.elbow_direction * Vector3(side, 1.0, 1.0)
	var wrist: Vector3 = TwoBoneIk.reach(shoulder, hand, upper, lower)
	var elbow: Vector3 = TwoBoneIk.solve(shoulder, hand, upper, lower, pole)
	_upper_arms[index].transform = TwoBoneIk.segment(shoulder, elbow, Vector3.FORWARD)
	_forearms[index].transform = TwoBoneIk.segment(elbow, wrist, Vector3.UP)


func _index(side: float) -> int:
	return 0 if side < 0.0 else 1
