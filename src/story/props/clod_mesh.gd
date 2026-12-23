class_name ClodMesh
extends RefCounted
## One lump of clay, pressed flat underneath: a ball of radius 1 with dents
## in it. Made once, and drawn many times in different sizes.

const SIDES: int = 16
const RINGS: int = 9
const DENT: float = 0.55
const DENT_FREQUENCY: float = 0.6
const MATERIAL: Material = preload("res://src/story/props/materials/clay.tres")

static var _mesh: ArrayMesh


static func shared() -> ArrayMesh:
	if _mesh == null:
		_mesh = _make()
	return _mesh


static func _make() -> ArrayMesh:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = DENT_FREQUENCY
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		# From straight up to a little below the ground.
		var down: float = 0.6 * PI * ring / RINGS
		for side: int in SIDES + 1:
			var turn: float = TAU * (side % SIDES) / SIDES
			var way: Vector3 = Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))
			tool.set_smooth_group(0)
			tool.add_vertex(way * (1.0 + DENT * noise.get_noise_3dv(way * 1.7)))
	for ring: int in RINGS:
		for side: int in SIDES:
			var first: int = ring * (SIDES + 1) + side
			var below: int = first + SIDES + 1
			for index: int in [first, below, first + 1, first + 1, below, below + 1]:
				tool.add_index(index)
	tool.generate_normals()
	tool.set_material(MATERIAL)
	return tool.commit()
