class_name CoatedLegs
extends Node3D
## What you see of yourself on your back: the padded coat, its shoulder in
## the jaws, and your legs and boots trailing. Limbs are borrowed from the
## figure friends see, wrapped in quilting. Shown only while HauledPlayer
## has the body; drawn after it, from where it says the body is.

const FIGURE: String = "res://src/player/player_figure.tscn"
const THIGH: float = 0.42
const SHIN: float = 0.42
const UPPER_ARM: float = 0.3
const FOREARM: float = 0.28
## Half the width of the hips and of the shoulders, m.
const HIP: float = 0.12
const SHOULDER: float = 0.24
const FOOT_HEIGHT: float = 0.09
## Boots fall outward, radians, and lie this far apart from the middle, m.
const TOES_OUT: float = 0.45
const FEET_APART: float = 0.15
const LYING_HIPS: float = 0.13
const COAT_COLOR: Color = Color(0.24, 0.205, 0.165)
## The suit's cloth, whose weave the coat's is.
const CLOTH_OF: String = "ShinMeshLeft"
const STRAP_COLOR: Color = Color(0.09, 0.075, 0.06)

var _rider: HauledPlayer
var _coat: StandardMaterial3D
var _strap: StandardMaterial3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _upper_arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _trunk: Node3D


func _init(rider: HauledPlayer) -> void:
	name = &"CoatedLegs"
	_rider = rider
	process_priority = HauledPlayer.AFTER_THE_OTHERS + 1


func _ready() -> void:
	_strap = StandardMaterial3D.new()
	_strap.albedo_color = STRAP_COLOR
	_strap.roughness = 0.7
	var figure: Node = (load(FIGURE) as PackedScene).instantiate()
	_coat = _cloth(figure.get_node(^"ShinLeft"))
	for side: String in ["Left", "Right"]:
		_thighs.append(_borrow(figure, "Thigh" + side))
		_shins.append(_borrow(figure, "Shin" + side))
		_feet.append(_borrow(figure, "Foot" + side))
		_roll_up(_thighs[-1], 0.135, 0.12, 0.04, 0.36, 3, Vector3.ONE)
		for arm: Array[Node3D] in [_upper_arms, _forearms]:
			var part: Node3D = Node3D.new()
			add_child(part)
			arm.append(part)
		_roll_up(_upper_arms[-1], 0.085, 0.078, 0.0, UPPER_ARM, 3, Vector3.ONE)
		_roll_up(_forearms[-1], 0.078, 0.066, 0.0, FOREARM, 3, Vector3.ONE)
		_ring(_forearms[-1], 0.045, 0.072, Vector3(0.0, -FOREARM, 0.0), Vector3.ONE)
	figure.free()
	_trunk = Node3D.new()
	add_child(_trunk)
	_build_trunk()
	visible = false


func _process(_delta: float) -> void:
	visible = not _rider.is_free() and _rider.fallen() > 0.15
	if not visible:
		return
	var drawn: Array = _rider.drawn()
	var shoulders: Vector3 = drawn[0]
	var hips: Vector3 = drawn[1]
	var feet: Vector3 = drawn[2]
	var facing: float = drawn[3]
	var roll: float = drawn[4]
	var along: Vector3 = Vector3(-sin(facing), 0.0, -cos(facing))
	var right: Vector3 = along.cross(Vector3.UP)
	_trunk.global_transform = TwoBoneIk.segment(shoulders, hips, Vector3.UP).rotated_local(
		Vector3.UP, roll
	)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var hip: Vector3 = hips + right * side * HIP
		# The feet slew a little against the swing of the shoulders.
		var foot: Vector3 = (
			feet + right * (side * FEET_APART - roll * 1.6) + Vector3.UP * FOOT_HEIGHT
		)
		var end: Vector3 = TwoBoneIk.reach(hip, foot, THIGH, SHIN)
		var knee: Vector3 = TwoBoneIk.solve(hip, foot, THIGH, SHIN, Vector3.UP + right * side * 0.5)
		_thighs[index].global_transform = TwoBoneIk.segment(hip, knee, Vector3.UP)
		_shins[index].global_transform = TwoBoneIk.segment(knee, end, Vector3.UP)
		_feet[index].global_transform = Transform3D(_boot(along, side, roll), end)
		_trail_arm(index, side, shoulders, along, right)


## A boot on its heel: the sole faces away and the toes point up and out.
func _boot(along: Vector3, side: float, roll: float) -> Basis:
	var toes: Vector3 = Vector3.UP.rotated(along, side * TOES_OUT + roll * 2.0)
	return Basis.looking_at(toes, -along)


## Arms drag along beside you, hands toward the feet.
func _trail_arm(
	index: int, side: float, shoulders: Vector3, along: Vector3, right: Vector3
) -> void:
	var ground: float = _rider.body.feet.y
	var from: Vector3 = shoulders + right * side * SHOULDER
	var hand: Vector3 = shoulders + right * side * 0.5 + along * 0.38
	hand.y = ground + 0.07
	var end: Vector3 = TwoBoneIk.reach(from, hand, UPPER_ARM, FOREARM)
	var elbow: Vector3 = TwoBoneIk.solve(
		from, hand, UPPER_ARM, FOREARM, right * side + Vector3.DOWN * 0.3
	)
	_upper_arms[index].global_transform = TwoBoneIk.segment(from, elbow, Vector3.UP)
	_forearms[index].global_transform = TwoBoneIk.segment(elbow, end, Vector3.UP)


## Hangs down its own -Y from the shoulders to the hips, its front -Z:
## padding sewn across in rolls, and a belt.
func _build_trunk() -> void:
	_roll_up(_trunk, 0.17, 0.15, -0.09, 0.66, 6, Vector3(1.25, 1.0, 0.7))
	for side: float in [-1.0, 1.0]:
		var shoulder: Node3D = Node3D.new()
		shoulder.position = Vector3(side * 0.17, -0.09, 0.03)
		shoulder.rotation.z = side * 0.95
		_trunk.add_child(shoulder)
		_roll_up(shoulder, 0.09, 0.085, 0.0, 0.16, 2, Vector3.ONE)
	_ring(_trunk, 0.125, 0.165, Vector3(0.0, -0.5, 0.0), Vector3(1.27, 1.6, 0.74))


## `count` rolls of padding down `under`'s -Y from `top`, over `length` m,
## narrowing from `wide` to `narrow` m.
func _roll_up(
	under: Node3D, wide: float, narrow: float, top: float, length: float, count: int,
	shape: Vector3
) -> void:
	var each: float = length / count
	for index: int in count:
		var roll: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = lerpf(wide, narrow, float(index) / maxf(count - 1.0, 1.0))
		# Fatter than its share, so that the seams are creases and not gaps.
		ball.height = each * 1.75
		ball.radial_segments = 28
		ball.rings = 10
		ball.material = _coat
		roll.mesh = ball
		roll.position.y = top - each * (index + 0.5)
		roll.scale = shape
		under.add_child(roll)


func _ring(under: Node3D, inner: float, outer: float, at: Vector3, shape: Vector3) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.material = _strap
	ring.mesh = torus
	ring.position = at
	ring.scale = shape
	under.add_child(ring)


func _borrow(figure: Node, part_name: String) -> Node3D:
	var part: Node3D = figure.get_node(NodePath(part_name)) as Node3D
	figure.remove_child(part)
	part.owner = null
	add_child(part)
	return part


## The suit's cloth in the coat's own colour.
func _cloth(shin: Node) -> StandardMaterial3D:
	var suit: MeshInstance3D = shin.get_node(NodePath(CLOTH_OF)) as MeshInstance3D
	var cloth: StandardMaterial3D = suit.mesh.surface_get_material(0).duplicate()
	cloth.albedo_color = COAT_COLOR
	cloth.normal_scale = 0.9
	return cloth
