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
## The rolls of the trunk: how wide the first and the last are, where they
## begin and how far they go, m, and how many.
const TRUNK_WIDE: Vector2 = Vector2(0.17, 0.15)
const TRUNK_TOP: float = -0.09
const TRUNK_LENGTH: float = 0.66
const TRUNK_ROLLS: int = 6
const TRUNK_SHAPE: Vector3 = Vector3(1.25, 1.0, 0.7)
## A roll is this much longer than its share, so that the seams across are
## creases and not gaps.
const FATNESS: float = 1.75
## Where seams go down the coat, in half widths from the middle, and how
## thick they are, in radii of the roll.
const SEAMS: Array[float] = [-0.6, 0.0, 0.6]
const SEAM_THICK: float = 0.018
const COAT_COLOR: Color = Color(0.4, 0.345, 0.275)
const BOOT_COLOR: Color = Color(0.115, 0.085, 0.065)
const SOLE_COLOR: Color = Color(0.05, 0.047, 0.045)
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
	var shin: Node = figure.get_node(^"ShinLeft")
	_coat = _cloth(shin, COAT_COLOR)
	var leather: StandardMaterial3D = _cloth(shin, BOOT_COLOR)
	var rubber: StandardMaterial3D = _cloth(shin, SOLE_COLOR)
	for side: String in ["Left", "Right"]:
		for plate: String in ["Knee", "ShinPlate"]:
			figure.get_node(NodePath("Shin%s/%s%s" % [side, plate, side])).free()
		_thighs.append(_borrow(figure, "Thigh" + side))
		_shins.append(_borrow(figure, "Shin" + side))
		_feet.append(PaddedBoot.new(leather, rubber))
		add_child(_feet[-1])
		_roll_up(_thighs[-1], 0.135, 0.12, 0.04, 0.36, 3, Vector3.ONE)
		_roll_up(_shins[-1], 0.105, 0.09, 0.03, 0.3, 3, Vector3.ONE)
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
	_roll_up(
		_trunk, TRUNK_WIDE.x, TRUNK_WIDE.y, TRUNK_TOP, TRUNK_LENGTH, TRUNK_ROLLS,
		TRUNK_SHAPE
	)
	for side: float in [-1.0, 1.0]:
		var shoulder: Node3D = Node3D.new()
		shoulder.position = Vector3(side * 0.17, -0.09, 0.03)
		shoulder.rotation.z = side * 0.95
		_trunk.add_child(shoulder)
		_roll_up(shoulder, 0.09, 0.085, 0.0, 0.16, 2, Vector3.ONE)
	_sew()
	_ring(_trunk, 0.125, 0.165, Vector3(0.0, -0.5, 0.0), Vector3(1.27, 1.6, 0.74))


## Seams sewn down the coat over its rolls, the middle one where it closes.
func _sew() -> void:
	var each: float = TRUNK_LENGTH / TRUNK_ROLLS
	for index: int in TRUNK_ROLLS:
		var wide: float = lerpf(TRUNK_WIDE.x, TRUNK_WIDE.y, float(index) / (TRUNK_ROLLS - 1))
		for across: float in SEAMS:
			var share: float = sqrt(1.0 - across * across)
			var seam: MeshInstance3D = MeshInstance3D.new()
			var loop: TorusMesh = TorusMesh.new()
			loop.inner_radius = 1.0 - SEAM_THICK
			loop.outer_radius = 1.0 + SEAM_THICK
			loop.rings = 48
			loop.ring_segments = 6
			loop.material = _strap
			seam.mesh = loop
			# A hoop round the roll, standing along the body.
			seam.basis = Basis(
				Vector3(0.0, each * FATNESS * 0.5 * share, 0.0), Vector3(wide, 0.0, 0.0),
				Vector3(0.0, 0.0, wide * TRUNK_SHAPE.z * share)
			)
			seam.position = Vector3(
				across * wide * TRUNK_SHAPE.x, TRUNK_TOP - each * (index + 0.5), 0.0
			)
			_trunk.add_child(seam)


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
		ball.height = each * FATNESS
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
	for limb: MeshInstance3D in part.get_children():
		limb.material_override = _coat
	return part


## The suit's cloth, grain and all, in a colour of its own.
func _cloth(shin: Node, color: Color) -> StandardMaterial3D:
	var suit: MeshInstance3D = shin.get_node(NodePath(CLOTH_OF)) as MeshInstance3D
	var cloth: StandardMaterial3D = suit.mesh.surface_get_material(0).duplicate()
	cloth.albedo_color = color
	cloth.normal_scale = 0.9
	return cloth
