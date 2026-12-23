class_name CarriedLidHands
extends Node3D
## The player's own gloved hands on the lid they carry, as they see them: one
## round each side of it, thumbs on the near face, forearms coming up from
## below the picture. Arms and cloth are the figure's that friends see.
## Cosmetic; it moves with the lid it is on.

const FIGURE: String = "res://src/player/player_figure.tscn"
## Half as thick as the folded lid, m.
const HALF_LID: float = 0.048
const FINGERS: int = 4
const FINGER_RADIUS: float = 0.015
const FINGER_APART: float = 0.027
const PALM: Vector3 = Vector3(0.07, 0.125, 0.16)
## From the elbow to the wrist, m.
const FOREARM: float = 0.31
## How much finer and flatter the grain of the cloth is up close.
const CLOSE_UP_SCALE: float = 3.0
const CLOSE_UP_DEPTH: float = 0.3

## Where each hand has the lid's edge and which way is out from there, in the
## plane of the lid (x aside, y up), m; and which elbow the arm comes from.
@export var left_grip: Vector2 = Vector2(-0.475, 0.425)
@export var left_out: Vector2 = Vector2(-1.0, 0.0)
@export var left_elbow: Vector3 = Vector3(-0.6, 0.18, 0.2)
@export var right_grip: Vector2 = Vector2(0.25, 0.4)
@export var right_out: Vector2 = Vector2(1.0, 1.0)
@export var right_elbow: Vector3 = Vector3(0.56, 0.2, 0.2)


func _ready() -> void:
	var figure: Node = (load(FIGURE) as PackedScene).instantiate()
	_add_arm(figure.get_node(^"ForearmLeft"), left_grip, left_out, left_elbow)
	_add_arm(figure.get_node(^"ForearmRight"), right_grip, right_out, right_elbow)
	figure.free()


func _add_arm(forearm: Node3D, grip: Vector2, out: Vector2, elbow: Vector3) -> void:
	var away: Vector3 = Vector3(out.x, out.y, 0.0).normalized()
	var hand: Node3D = Node3D.new()
	hand.basis = Basis(away, Vector3.BACK.cross(away), Vector3.BACK)
	hand.position = Vector3(grip.x, grip.y, 0.0)
	add_child(hand)
	var cloth: Material = _close_up(
		(forearm.get_child(0) as MeshInstance3D).mesh.surface_get_material(0)
	)
	var palm: SphereMesh = SphereMesh.new()
	palm.radius = 0.5
	palm.height = 1.0
	_add_part(hand, palm, cloth, Vector3(PALM.x * 0.4, 0.0, 0.01)).scale = PALM
	var around: float = HALF_LID + FINGER_RADIUS
	for index: int in FINGERS:
		var along: float = (index - (FINGERS - 1) * 0.5) * FINGER_APART
		# Round the edge, and then flat on the far side.
		_add_part(hand, _finger(0.085), cloth, Vector3(FINGER_RADIUS, along, -0.02), Vector3.RIGHT)
		_add_part(hand, _finger(0.08), cloth, Vector3(-0.025, along, -around), Vector3.BACK)
	var upward: float = signf(hand.basis.y.y) * PALM.y * 0.25
	_add_part(hand, _finger(0.09), cloth, Vector3(-0.015, upward, around), Vector3(0.0, 0.25, 1.0))
	forearm.get_parent().remove_child(forearm)
	forearm.owner = null
	add_child(forearm)
	for part: MeshInstance3D in forearm.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = _close_up(part.mesh.surface_get_material(0))
	var wrist: Vector3 = hand.transform * Vector3(PALM.x * 0.7, 0.0, HALF_LID)
	var from: Vector3 = wrist + (elbow - wrist).normalized() * FOREARM
	forearm.transform = TwoBoneIk.segment(from, wrist, Vector3.UP)


## `of`, made to be seen from ten metres off, with a grain that is right for
## an arm's length.
func _close_up(of: StandardMaterial3D) -> StandardMaterial3D:
	var near: StandardMaterial3D = of.duplicate()
	near.uv1_scale *= CLOSE_UP_SCALE
	near.normal_scale *= CLOSE_UP_DEPTH
	return near


func _finger(length: float) -> CapsuleMesh:
	var finger: CapsuleMesh = CapsuleMesh.new()
	finger.radius = FINGER_RADIUS
	finger.height = length
	finger.radial_segments = 12
	finger.rings = 4
	return finger


## `turn_about` is what a finger is turned a quarter about, to lie across.
func _add_part(
	to: Node3D, mesh: PrimitiveMesh, of: Material, at: Vector3, turn_about: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	mesh.material = of
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	if turn_about != Vector3.ZERO:
		part.basis = Basis(turn_about.normalized(), PI * 0.5)
	to.add_child(part)
	return part
