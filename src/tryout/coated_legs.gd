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
const COAT_COLOR: Color = Color(0.2, 0.165, 0.125)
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
	_coat = _quilting()
	_strap = StandardMaterial3D.new()
	_strap.albedo_color = STRAP_COLOR
	_strap.roughness = 0.7
	var figure: Node = (load(FIGURE) as PackedScene).instantiate()
	for side: String in ["Left", "Right"]:
		_thighs.append(_borrow(figure, "Thigh" + side))
		_shins.append(_borrow(figure, "Shin" + side))
		_feet.append(_borrow(figure, "Foot" + side))
		_pad(_thighs[-1], 0.125, 0.46, Vector3(0.0, -0.19, 0.0))
		for arm: Array[Node3D] in [_upper_arms, _forearms]:
			var part: Node3D = Node3D.new()
			add_child(part)
			arm.append(part)
		_pad(_upper_arms[-1], 0.085, 0.42, Vector3(0.0, -0.14, 0.0))
		_pad(_forearms[-1], 0.075, 0.36, Vector3(0.0, -0.13, 0.0))
		_ring(_forearms[-1], 0.05, 0.085, Vector3(0.0, -0.27, 0.0))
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


## Hangs down its own -Y from the shoulders to the hips, its front -Z.
func _build_trunk() -> void:
	var chest: MeshInstance3D = _pad(_trunk, 0.17, 0.62, Vector3(0.0, -0.3, 0.0))
	chest.scale = Vector3(1.3, 1.0, 0.72)
	var skirt: MeshInstance3D = _pad(_trunk, 0.19, 0.42, Vector3(0.0, -0.52, 0.02))
	skirt.scale = Vector3(1.15, 1.0, 0.66)
	for side: float in [-1.0, 1.0]:
		var shoulder: MeshInstance3D = _pad(_trunk, 0.115, 0.27, Vector3(side * 0.21, -0.05, 0.0))
		shoulder.rotation.z = side * 0.9
	for down: float in [0.16, 0.33, 0.48]:
		var strap: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.24, 0.035, 0.02)
		box.material = _strap
		strap.mesh = box
		strap.position = Vector3(0.0, -down, -0.128)
		_trunk.add_child(strap)


func _pad(under: Node3D, radius: float, height: float, at: Vector3) -> MeshInstance3D:
	var pad: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = height
	capsule.radial_segments = 24
	capsule.rings = 6
	capsule.material = _coat
	pad.mesh = capsule
	pad.position = at
	under.add_child(pad)
	return pad


func _ring(under: Node3D, inner: float, outer: float, at: Vector3) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.material = _strap
	ring.mesh = torus
	ring.position = at
	under.add_child(ring)


func _borrow(figure: Node, part_name: String) -> Node3D:
	var part: Node3D = figure.get_node(NodePath(part_name)) as Node3D
	figure.remove_child(part)
	part.owner = null
	add_child(part)
	return part


## Thick cloth stitched across: the seams are in the normal map.
func _quilting() -> StandardMaterial3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.022
	noise.fractal_octaves = 2
	var seams: NoiseTexture2D = NoiseTexture2D.new()
	seams.width = 256
	seams.height = 256
	seams.seamless = true
	seams.as_normal_map = true
	seams.bump_strength = 6.0
	seams.noise = noise
	var worn: Gradient = Gradient.new()
	worn.colors = PackedColorArray([Color(0.78, 0.78, 0.78), Color(0.98, 0.98, 0.98)])
	var rough: NoiseTexture2D = NoiseTexture2D.new()
	rough.width = 256
	rough.height = 256
	rough.seamless = true
	rough.color_ramp = worn
	rough.noise = noise
	var cloth: StandardMaterial3D = StandardMaterial3D.new()
	cloth.albedo_color = COAT_COLOR
	cloth.roughness_texture = rough
	cloth.normal_enabled = true
	cloth.normal_texture = seams
	cloth.uv1_triplanar = true
	cloth.uv1_scale = Vector3(3.0, 3.0, 3.0)
	return cloth
