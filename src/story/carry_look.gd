class_name CarryLook
extends Node
## Draws the lid a player carries, on every peer: in both hands of another
## peer's player, whose rifle hangs across the back, and along the lower edge
## of this peer's own view, with the rifle hanging out of sight. The lid is
## in the hands from the moment the host says so and gone as it is put down;
## the rifle takes its time both ways. Cosmetic only.
##
## Child of PlayerHandsLink, which tells it what is carried.

const LID_SCENE: String = "res://src/story/carried_lid.tscn"
const VIEW_SCENE: String = "res://src/story/carried_lid_view.tscn"
const SETTINGS: CarryLookSettings = preload("res://src/story/default_carry_look_settings.tres")

## What the carrier's body is doing: the lid sways with it in their view.
var movement_state: MovementState

var _weapon: Weapon
## Another peer's player as this peer sees it; null for this peer's own.
var _figure: PlayerFigure
## What this peer's own player sees through.
var _camera: Camera3D
## What the lid hangs from while it is carried, else null.
var _lid: Node3D
## Where the weapon is when the hands are on it.
var _weapon_rest: Transform3D
## 0 rifle in hand to 1 lid up and rifle hanging, at a constant rate.
var _progress: float = 0.0


## `figure` is null for this peer's own player.
func _init(weapon: Weapon, figure: PlayerFigure, camera: Camera3D) -> void:
	name = &"CarryLook"
	_weapon = weapon
	_figure = figure
	_camera = camera


func _ready() -> void:
	_weapon_rest = _weapon.transform
	set_process(false)


func _exit_tree() -> void:
	_drop_lid()


## Shows lid `lid_id` as carried, or none for &"".
func show_lid(lid_id: StringName) -> void:
	if (lid_id != &"") == (_lid != null):
		return
	if lid_id == &"":
		_drop_lid()
	elif _figure != null:
		_lid = (load(LID_SCENE) as PackedScene).instantiate()
		_figure.get_back().add_child(_lid)
		_figure.hold([_lid.get_node(^"GripRight"), _lid.get_node(^"GripLeft")])
	else:
		_lid = Node3D.new()
		_camera.add_child(_lid)
		var view: WeaponViewmodel = (load(VIEW_SCENE) as PackedScene).instantiate()
		view.recoil = RecoilPattern.new()
		view.movement_state = movement_state
		_lid.add_child(view)
	set_process(true)
	_pose()


## Whether a lid is drawn, for checks.
func is_showing_lid() -> bool:
	return _lid != null


## The lid being drawn, or null.
func get_lid() -> Node3D:
	return _lid


func _process(delta: float) -> void:
	var target: float = 1.0 if _lid != null else 0.0
	_progress = move_toward(_progress, target, delta / SETTINGS.seconds)
	_pose()
	if _progress == 0.0 and _lid == null:
		set_process(false)


func _drop_lid() -> void:
	if _lid == null:
		return
	if _figure != null:
		_figure.hold(_weapon.get_grip_points())
	_lid.queue_free()
	_lid = null


func _pose() -> void:
	var amount: float = smoothstep(0.0, 1.0, _progress)
	if _figure != null:
		_pose_others(amount)
	else:
		_pose_own(amount)


func _pose_own(amount: float) -> void:
	var hanging: Transform3D = _weapon_rest * CarryLookSettings.placed(
		SETTINGS.own_rifle_offset, SETTINGS.own_rifle_rotation_degrees
	)
	_weapon.transform = _weapon_rest.interpolate_with(hanging, amount)
	if _lid != null:
		_lid.position = Vector3.DOWN * SETTINGS.own_lid_drop * (1.0 - amount)


func _pose_others(amount: float) -> void:
	var back: Node3D = _figure.get_back()
	var slung: Transform3D = back.global_transform * CarryLookSettings.placed(
		SETTINGS.rifle_offset, SETTINGS.rifle_rotation_degrees
	)
	var holder: Node3D = _weapon.get_parent_node_3d()
	var hanging: Transform3D = holder.global_transform.affine_inverse() * slung
	_weapon.transform = _weapon_rest.interpolate_with(hanging, amount)
	if _lid != null:
		var held: Transform3D = _figure.global_transform * CarryLookSettings.placed(
			Vector3.ZERO, SETTINGS.lid_rotation_degrees
		)
		held.origin = back.global_transform * SETTINGS.lid_offset
		held.origin += Vector3.DOWN * SETTINGS.lid_drop * (1.0 - amount)
		var least: float = _figure.global_position.y + SETTINGS.lid_least_height
		var kept_up: float = maxf(least - held.origin.y, 0.0)
		held.origin.y += kept_up
		held.origin -= _figure.global_basis.z * SETTINGS.lid_push_out * kept_up
		_lid.global_transform = held
