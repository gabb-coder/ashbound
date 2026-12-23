class_name Rag
extends MeshInstance3D
## A torn strip of cloth hanging limp from a pole, to find the sledge by. It
## hangs from its own top edge, in folds, narrower and more ragged the
## further down.

@export var size: Vector2 = Vector2(0.34, 0.8)
## Depth of its folds at the bottom, m.
@export var fold: float = 0.045
@export var material: Material

const COLUMNS: int = 14
const ROWS: int = 16


func _ready() -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in ROWS + 1:
		for column: int in COLUMNS + 1:
			tool.set_smooth_group(0)
			tool.add_vertex(_point(float(column) / COLUMNS, float(row) / ROWS))
	for row: int in ROWS:
		for column: int in COLUMNS:
			var first: int = row * (COLUMNS + 1) + column
			var below: int = first + COLUMNS + 1
			for index: int in [first, first + 1, below, first + 1, below + 1, below]:
				tool.add_index(index)
	tool.generate_normals()
	tool.set_material(material)
	mesh = tool.commit()


## `across` and `down` are 0 to 1, from the pole and from the top.
func _point(across: float, down: float) -> Vector3:
	var width: float = size.x * (1.0 - 0.3 * down * down)
	var tear: float = 0.09 * sin(across * 17.0) + 0.06 * sin(across * 41.0 + 1.0)
	# The free corner sags: only the side at the pole is held.
	var sag: float = 0.16 * across * across * size.x
	var depth: float = fold * (0.35 + down) * sin(across * 11.0 + down * 1.6)
	return Vector3(across * width, -down * size.y * (1.0 + tear * down) - sag, depth)
