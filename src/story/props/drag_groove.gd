class_name DragGroove
extends Node3D
## The mark somebody leaves being dragged over ash: a shallow trough with a
## ridge down each side, laid on the ground as it is made, and dust off the
## heels while they move. It is made in pieces, of which only the newest ever
## changes, so a long one costs no more to add to than a short one. One that is
## there already is laid whole (lay).

const WIDTH: float = 0.62
## How far apart its cross-sections are, m, and how far it lies above the
## ground, m.
const SPACING: float = 0.16
const LIFT: float = 0.012
## Cross-sections to a piece.
const PIECE_ROWS: int = 40
## Heights across it, 0 to 1 of its width from the left, m: ridge, trough,
## ridge. Its shading comes from these.
const PROFILE: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.13, 0.035), Vector2(0.27, 0.004), Vector2(0.5, 0.001),
	Vector2(0.73, 0.004), Vector2(0.87, 0.035), Vector2(1.0, 0.0),
]
## How light (sRGB) the ash is that was turned up: in the trough, and on the
## ridges. Both are darker than what has lain in the open.
const TONES: Vector2 = Vector2(0.17, 0.27)
const DIRT_PUFF: String = "res://src/weapons/impacts/dirt_impact.tscn"
## Slower than this, m/s, the heels raise none.
const DUST_SPEED: float = 1.0
## Ash is grey: what colour it has, the low sun gives it.
const DUST_COLOR: Color = Color(0.6, 0.62, 0.66, 0.34)
## It hugs the ground: how wide and how high a puff is, m, and how far to
## either side and along the drag they come up.
const PUFF_SIZE: Vector2 = Vector2(0.85, 0.4)
const DUST_FROM: Vector3 = Vector3(0.42, 0.02, 0.2)
const DUST_PUFFS: int = 30
const DUST_SECONDS: float = 1.5

## The middle of the piece being made and the way across it, row by row, and
## how many rows of the same mark came before it.
var _points: PackedVector3Array = []
var _sides: PackedVector3Array = []
var _rows_before: int = 0
var _piece: MeshInstance3D
var _pieces: Array[MeshInstance3D] = []
var _ash: StandardMaterial3D
var _dust: GPUParticles3D


func _init() -> void:
	name = &"DragGroove"
	_ash = StandardMaterial3D.new()
	_ash.vertex_color_use_as_albedo = true
	# Otherwise one renderer reads the tones as linear and the other as sRGB.
	_ash.vertex_color_is_srgb = true
	_ash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ash.roughness = 1.0
	_ash.metallic_specular = 0.1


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
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = DUST_FROM
	drift.direction = Vector3.UP
	drift.initial_velocity_min = 0.15
	drift.initial_velocity_max = 0.6
	drift.damping_min = 0.6
	drift.damping_max = 1.2
	drift.gravity = Vector3(0.0, -0.15, 0.0)
	drift.spread = 88.0
	drift.scale_max = 2.0
	_dust.process_material = drift
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(DUST_COLOR, 0.0), DUST_COLOR, Color(DUST_COLOR, 0.0)])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = fade
	drift.color_ramp = ramp
	var puff: QuadMesh = _dust.draw_pass_1.duplicate()
	puff.size = PUFF_SIZE
	var look: StandardMaterial3D = puff.material.duplicate()
	# The browser's renderer draws nothing at all of a puff that fades where
	# it meets the ground (Godot 4.4.1).
	look.proximity_fade_enabled = false
	# A low sun shines through dust, a little.
	look.backlight = Color(0.12, 0.12, 0.12)
	puff.material = look
	_dust.draw_pass_1 = puff
	add_child(_dust)


## The heels are at `at`, on the ground, going at `speed` m/s.
func trail(at: Vector3, speed: float) -> void:
	_dust.global_position = at + Vector3.UP * 0.06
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
	if _points.size() == PIECE_ROWS:
		_begin_piece()
	_points.append(at)
	_sides.append(side)
	_rebuild()


## Nobody is being dragged; the mark stays, and the next one is a new one.
func stop() -> void:
	_dust.emitting = false
	_points.clear()
	_sides.clear()
	_rows_before = 0
	_piece = null


## A whole mark at once, along `points` on the ground (along() makes them), in
## this node's own space. No dust: nobody is being dragged now.
func lay(points: PackedVector3Array) -> void:
	stop()
	for index: int in points.size():
		if _points.size() == PIECE_ROWS:
			_rebuild()
			_begin_piece()
		var step: Vector3 = points[maxi(index, 1)] - points[maxi(index, 1) - 1]
		step.y = 0.0
		_points.append(points[index])
		_sides.append(step.normalized().cross(Vector3.UP))
	if _points.size() > 1:
		_rebuild()
	stop()


## The points of a mark for lay(), straight from `from` to `to`. `height_at`:
## (x: float, z: float) -> float, how high the ground is there.
static func along(from: Vector3, to: Vector3, height_at: Callable) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var steps: int = maxi(ceili(Vector2(to.x - from.x, to.z - from.z).length() / SPACING), 1)
	for step: int in steps + 1:
		var at: Vector3 = from.lerp(to, float(step) / steps)
		points.append(Vector3(at.x, height_at.call(at.x, at.z), at.z))
	return points


## The meshes the marks are made of, oldest first.
func get_pieces() -> Array[MeshInstance3D]:
	return _pieces


## Goes on from the last row of the piece that is full.
func _begin_piece() -> void:
	_rows_before += _points.size() - 1
	_points = _points.slice(-1)
	_sides = _sides.slice(-1)
	_piece = null


func _rebuild() -> void:
	if _piece == null:
		_piece = MeshInstance3D.new()
		_piece.mesh = ArrayMesh.new()
		_piece.material_override = _ash
		_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_piece)
		_pieces.append(_piece)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: int = PROFILE.size()
	for index: int in _points.size():
		var row: int = _rows_before + index
		# Ragged edges: the width wanders with the ground.
		var ragged: float = 1.0 + 0.14 * sin(row * 1.7) + 0.09 * sin(row * 4.3)
		# It starts from nothing.
		var fade: float = clampf(row / 4.0, 0.0, 1.0)
		for part: int in across:
			var column: Vector2 = PROFILE[part]
			var out: float = (column.x - 0.5) * WIDTH * ragged
			var edge: float = 1.0 - absf(column.x - 0.5) * 2.0
			var tone: float = lerpf(TONES.x, TONES.y, clampf(column.y / 0.035, 0.0, 1.0))
			tool.set_color(Color(tone, tone * 0.96, tone * 0.92, minf(edge * 4.0, 0.7) * fade))
			tool.set_normal((Vector3.UP - _sides[index] * _slope(part)).normalized())
			tool.add_vertex(
				_points[index] + _sides[index] * out + Vector3.UP * (LIFT + column.y * ragged)
			)
	for row: int in _points.size() - 1:
		for column: int in across - 1:
			var here: int = row * across + column
			for corner: int in [here, here + across, here + 1, here + 1, here + across, here + across + 1]:
				tool.add_index(corner)
	var mesh: ArrayMesh = _piece.mesh
	mesh.clear_surfaces()
	tool.commit(mesh)


## How steeply PROFILE climbs at its `part`th height, m per m.
func _slope(part: int) -> float:
	var left: Vector2 = PROFILE[maxi(part - 1, 0)]
	var right: Vector2 = PROFILE[mini(part + 1, PROFILE.size() - 1)]
	return (right.y - left.y) / ((right.x - left.x) * WIDTH)
