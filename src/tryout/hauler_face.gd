class_name HaulerFace
extends BoneAttachment3D
## What the fetcher's face has here over any Ashmaw's: lips that close over
## its teeth when it means no harm, and wet eyes, which catch what light there
## is. On its head bone; drawn from its HaulExpression.

## The right eye's lids, closed over an Ashmaw's own dull bulge of an eye: where
## from the head's centre, and their size each way from their middle, m.
const LIDS_AT: Vector3 = Vector3(0.094, 0.052, -0.08)
const LIDS_SIZE: Vector3 = Vector3(0.029, 0.036, 0.056)
## The eye that looks out between them: where, and its size, m. It is seen from
## a hand's breadth away, so it is no larger than a big animal's.
const EYE_AT: Vector3 = Vector3(0.111, 0.053, -0.092)
const EYE_SIZE: Vector3 = Vector3(0.014, 0.013, 0.019)
const EYE_ROUGHNESS: float = 0.3
const EYE_COLOR: Color = Color(0.07, 0.04, 0.02)
## How quickly the lips close and part, per second.
const LIPS_RATE: float = 5.0
## The closed mouth, back to front, from the head's centre: how far along,
## its height, half its width and half its depth, m.
const MOUTH: Array[Vector4] = [
	Vector4(0.0, -0.05, 0.075, 0.03), Vector4(-0.045, -0.056, 0.092, 0.05),
	Vector4(-0.095, -0.058, 0.086, 0.052), Vector4(-0.15, -0.056, 0.07, 0.047),
	Vector4(-0.2, -0.054, 0.056, 0.04), Vector4(-0.24, -0.05, 0.038, 0.029),
	Vector4(-0.262, -0.046, 0.016, 0.013),
]
const SIDES: int = 18

var _expression: HaulExpression
var _lips: MeshInstance3D
var _closed: float = 0.0


func _init(expression: HaulExpression, hide: Material) -> void:
	name = &"HaulerFace"
	_expression = expression
	bone_idx = MonsterBones.Bone.HEAD
	var rings: Array[TubeBuilder.Ring] = []
	for cut: Vector4 in MOUTH:
		rings.append(TubeBuilder.ring(Vector3(0.0, cut.y, cut.x), cut.z, cut.w, 0))
	var tubes: TubeBuilder = TubeBuilder.new()
	tubes.add_tube(rings, SIDES)
	var shape: ArrayMesh = ArrayMesh.new()
	tubes.commit(shape, hide)
	_lips = MeshInstance3D.new()
	_lips.mesh = shape
	_lips.visible = false
	add_child(_lips)
	_add_lids(hide)
	_add_eyes()


## Puts it on `figure`, which must be in the tree.
static func put_on(figure: MonsterFigure) -> HaulerFace:
	var face: HaulerFace = HaulerFace.new(
		figure.expression as HaulExpression, figure.settings.hide_material
	)
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", false, false)[0]
	skeleton.add_child(face)
	face.bone_idx = MonsterBones.Bone.HEAD
	return face


func _add_lids(hide: Material) -> void:
	var balls: TubeBuilder = TubeBuilder.new()
	for side: float in [-1.0, 1.0]:
		balls.add_ball(0, LIDS_AT * Vector3(side, 1.0, 1.0), LIDS_SIZE, SIDES)
	var shape: ArrayMesh = ArrayMesh.new()
	balls.commit(shape, hide)
	var lids: MeshInstance3D = MeshInstance3D.new()
	lids.mesh = shape
	add_child(lids)


func _add_eyes() -> void:
	var wet: StandardMaterial3D = StandardMaterial3D.new()
	wet.albedo_color = EYE_COLOR
	wet.roughness = EYE_ROUGHNESS
	wet.metallic_specular = 0.4
	for side: float in [-1.0, 1.0]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 24
		ball.rings = 12
		ball.material = wet
		eye.mesh = ball
		eye.position = EYE_AT * Vector3(side, 1.0, 1.0)
		eye.scale = EYE_SIZE
		add_child(eye)


## How far the lips are closed, 0 to 1.
func get_closed() -> float:
	return _closed


func _process(delta: float) -> void:
	var wanted: float = 1.0 if _expression.is_gentle() else 0.0
	_closed = move_toward(_closed, wanted, LIPS_RATE * delta)
	_lips.visible = _closed > 0.0
	_lips.scale = Vector3(1.0, maxf(_closed, 0.01), 1.0)
