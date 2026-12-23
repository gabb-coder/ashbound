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
const DIRT_PUFF: String = "res://src/weapons/impacts/dirt_impact.tscn"
## Slower than this, m/s, the heels raise none.
const DUST_SPEED: float = 1.0
const DUST_COLOR: Color = Color(0.62, 0.55, 0.5, 0.42)
const DUST_PUFFS: int = 30
const DUST_SECONDS: float = 1.5

var _points: PackedVector3Array = []
var _sides: PackedVector3Array = []
var _built: ArrayMesh = ArrayMesh.new()
var _dust: GPUParticles3D


func _init() -> void:
	name = &"DragGroove"
	mesh = _built
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ash: StandardMaterial3D = StandardMaterial3D.new()
	ash.vertex_color_use_as_albedo = true
	ash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ash.roughness = 1.0
	ash.metallic_specular = 0.1
	material_override = ash


func _ready() -> void:
	# The puff a round raises from dirt, kept up for as long as the heels move.
	var struck: Node = (load(DIRT_PUFF) as PackedScene).instantiate()
	_dust = struck.get_node(^"Dust") as GPUParticles3D
	struck.remove_child(_dust)
	_dust.owner = null
	struck.free()
	_dust.one_shot = false
	_dust.explosiveness = 0.0
	_dust.emitting = false
	_dust.amount = DUST_PUFFS
	_dust.lifetime = DUST_SECONDS
	_dust.local_coords = false
	var drift: ParticleProcessMaterial = _dust.process_material.duplicate()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	drift.emission_sphere_radius = 0.18
	drift.initial_velocity_min = 0.2
	drift.initial_velocity_max = 0.9
	drift.damping_min = 0.6
	drift.damping_max = 1.2
	drift.gravity = Vector3(0.0, -0.1, 0.0)
	drift.spread = 60.0
	drift.scale_max = 2.0
	_dust.process_material = drift
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(DUST_COLOR, 0.0), DUST_COLOR, Color(DUST_COLOR, 0.0)])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = fade
	drift.color_ramp = ramp
	var puff: QuadMesh = _dust.draw_pass_1.duplicate()
	puff.size = Vector2(0.55, 0.55)
	var look: StandardMaterial3D = puff.material.duplicate()
	# The browser's renderer draws nothing at all of a puff that fades where
	# it meets the ground (Godot 4.4.1).
	look.proximity_fade_enabled = false
	# A low sun shines through dust.
	look.backlight = Color(0.9, 0.9, 0.9)
	puff.material = look
	_dust.draw_pass_1 = puff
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
			tool.set_color(Color(tone, tone * 0.93, tone * 0.87, minf(edge * 4.0, 0.7) * fade))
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
