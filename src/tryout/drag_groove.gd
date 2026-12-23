class_name DragGroove
extends MeshInstance3D
## The mark somebody leaves being dragged over ash: a shallow trough with a
## ridge down each side, laid on the ground as it is made, and dust off the
## heels while they move.

const WIDTH: float = 0.62
## How far apart its cross-sections are, m, and how far it lies above the
## ground, m.
const SPACING: float = 0.16
const LIFT: float = 0.012
## Heights across it, 0 to 1 of its width from the left, m: ridge, trough,
## ridge. Its shading comes from these.
const PROFILE: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.13, 0.035), Vector2(0.27, 0.004), Vector2(0.5, 0.001),
	Vector2(0.73, 0.004), Vector2(0.87, 0.035), Vector2(1.0, 0.0),
]
const DUST_SPEED: float = 1.0

var _points: PackedVector3Array = []
var _sides: PackedVector3Array = []
var _built: ArrayMesh = ArrayMesh.new()
var _dust: CPUParticles3D


func _init() -> void:
	name = &"DragGroove"
	mesh = _built
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ash: StandardMaterial3D = StandardMaterial3D.new()
	ash.vertex_color_use_as_albedo = true
	ash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ash.roughness = 0.95
	material_override = ash


func _ready() -> void:
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.amount = 26
	_dust.lifetime = 1.5
	_dust.local_coords = false
	_dust.mesh = _puff()
	_dust.direction = Vector3.UP
	_dust.spread = 55.0
	_dust.initial_velocity_min = 0.25
	_dust.initial_velocity_max = 0.9
	_dust.gravity = Vector3(0.0, -0.12, 0.0)
	_dust.damping_min = 0.6
	_dust.damping_max = 1.2
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 0.16
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.5
	var grow: Curve = Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))
	_dust.scale_amount_curve = grow
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([
		Color(0.4, 0.37, 0.35, 0.0), Color(0.4, 0.37, 0.35, 0.34), Color(0.4, 0.37, 0.35, 0.0)
	])
	_dust.color_ramp = fade
	add_child(_dust)


## The heels are at `at`, on the ground, going at `speed` m/s.
func trail(at: Vector3, speed: float) -> void:
	_dust.global_position = at + Vector3.UP * 0.08
	_dust.emitting = speed > DUST_SPEED
	if _points.is_empty():
		_points.append(at)
		return
	var step: Vector3 = at - _points[-1]
	step.y = 0.0
	if step.length() < SPACING:
		return
	var side: Vector3 = step.normalized().cross(Vector3.UP)
	if _sides.is_empty():
		_sides.append(side)
	_points.append(at)
	_sides.append(side)
	_rebuild()


## Nobody is being dragged; the mark stays, and the next one is a new one.
func stop() -> void:
	_dust.emitting = false


## All of it goes: a fresh try starts on clean ground.
func clear() -> void:
	stop()
	_points.clear()
	_sides.clear()
	_built.clear_surfaces()


func _rebuild() -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: int = PROFILE.size()
	for row: int in _points.size():
		# Ragged edges: the width wanders with the ground.
		var ragged: float = 1.0 + 0.14 * sin(row * 1.7) + 0.09 * sin(row * 4.3)
		# It starts from nothing.
		var fade: float = clampf(row / 4.0, 0.0, 1.0)
		for column: Vector2 in PROFILE:
			var out: float = (column.x - 0.5) * WIDTH * ragged
			var edge: float = 1.0 - absf(column.x - 0.5) * 2.0
			var tone: float = lerpf(0.055, 0.12, clampf(column.y / 0.035, 0.0, 1.0))
			tool.set_color(Color(tone, tone * 0.93, tone * 0.87, minf(edge * 4.0, 0.88) * fade))
			tool.add_vertex(
				_points[row] + _sides[row] * out + Vector3.UP * (LIFT + column.y * ragged)
			)
	for row: int in _points.size() - 1:
		for column: int in across - 1:
			var here: int = row * across + column
			for corner: int in [here, here + across, here + 1, here + 1, here + across, here + across + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	_built.clear_surfaces()
	tool.commit(_built)


func _puff() -> QuadMesh:
	var dot: Gradient = Gradient.new()
	dot.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	dot.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var soft: GradientTexture2D = GradientTexture2D.new()
	soft.gradient = dot
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = soft
	look.vertex_color_use_as_albedo = true
	look.roughness = 1.0
	look.backlight_enabled = true
	look.backlight = Color(0.45, 0.45, 0.45)
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.15
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	quad.material = look
	return quad
