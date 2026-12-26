class_name KitCladding
extends RefCounted
## Walls that are not of stone: sheet iron or boards on a frame of posts. Made
## to measure as the masonry is.

const MODULES: Dictionary[StringName, Vector3] = {
	&"sheet_wall": Vector3(3.6, 2.4, 0.14), &"board_wall": Vector3(3.6, 2.4, 0.14),
}
const RAISED: Array[StringName] = []
const BOARD: float = 0.2


static func build(work: KitWork, module: StringName) -> void:
	var half: float = work.size.x * 0.5
	var high: float = work.size.y
	work.solid(
		Vector3(0.0, high * 0.5 - 0.1, 0.0), Vector3(work.size.x, high + 0.2, 0.1),
		KitWork.METAL if module == &"sheet_wall" else KitWork.WOOD
	)
	var posts: int = maxi(roundi(work.size.x / 1.8) + 1, 2)
	for post: int in posts:
		var x: float = (float(post) / (posts - 1) - 0.5) * (work.size.x - 0.12)
		work.beam(
			Vector3(x, -0.4, -0.09), Vector3(x, high, -0.09), 0.12, 0.1, Vector3.RIGHT,
			Vector2(-1.0, -1.0), false
		)
	for y: float in [0.3, high - 0.12]:
		work.beam(
			Vector3(-half, y, -0.05), Vector3(half, y, -0.05), 0.09, 0.06, Vector3.UP,
			Vector2(-1.0, -1.0), false
		)
	var wide: float = KitRoof.SHEET_WIDE if module == &"sheet_wall" else BOARD
	var count: int = maxi(roundi(work.size.x / wide), 1)
	for index: int in count:
		var x: float = ((index + 0.5) / count - 0.5) * work.size.x
		var lost: float = work.rng.randf_range(0.0, 0.06)
		if module == &"sheet_wall":
			_sheet(work, x, work.size.x / count + 0.04, high - lost)
		else:
			work.beam(
				Vector3(x, -0.08, 0.0),
				Vector3(x + work.rng.randf_range(-0.01, 0.01), high - lost, 0.0),
				work.size.x / count - 0.01, 0.028, Vector3.RIGHT,
				Vector2(work.burn * 0.4, minf(work.burn * 1.3, 1.0)), false
			)


static func _sheet(work: KitWork, x: float, wide: float, high: float) -> void:
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = KitRoof.RUST[by.rng.randi() % KitRoof.RUST.size()] * by.rng.randf_range(0.7, 1.0)
	var rows: Array[PackedVector3Array] = []
	var columns: int = KitRoof.WAVES * 2 + 1
	for y: float in [high, high * 0.5, 0.3, -0.05]:
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in columns:
			row.append(
				Vector3(
					x + (float(column) / (columns - 1) - 0.5) * wide, y,
					KitRoof.WAVE_HIGH * (1.0 if column % 2 == 0 else -1.0)
				)
			)
		rows.append(row)
	by.skin(rows, true, [work.burn * 0.7, work.burn * 0.4, work.burn * 0.3, 0.5])
