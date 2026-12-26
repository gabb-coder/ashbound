class_name KitHamletSlates
extends RefCounted
## What the weather has taken out of a whole slope of slates. Drawn only.

## A whole slope has so many places where slates have gone, and a slate is so
## wide and shows so much of its length, m.
const GAPS: Vector2i = Vector2i(2, 4)
const GONE: Vector2 = Vector2(0.32, 0.22)
## The wet boards in the hole.
const BOARDS: Color = Color(0.13, 0.115, 0.1)


## Where slates have gone: the dark boards show, course by course and wider the
## lower, and one of them has caught a little further down. `rows`: the slope.
static func gaps(work: KitWork, plane: Transform3D, rows: Array[PackedVector3Array]) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.SLATES)
	var columns: int = rows[0].size() - 1
	var course_high: float = GONE.y / Vector2(work.size.y, work.size.z).length()
	var slipped: Color = by.tint * 0.86
	var dust: float = by.ash
	for gap: int in by.rng.randi_range(GAPS.x, GAPS.y):
		var from: Vector2 = Vector2(by.rng.randf_range(0.06, 0.86), by.rng.randf_range(0.1, 0.8))
		var courses: int = by.rng.randi_range(1, 3)
		by.tint = BOARDS * by.rng.randf_range(0.7, 1.2)
		by.ash = 0.0
		for course: int in courses:
			var wide: float = GONE.x * by.rng.randi_range(1, 2 + course) / work.size.x
			var left: float = clampf(from.x - wide * by.rng.randf(), 0.01, 0.98 - wide)
			var high: float = from.y + course * course_high
			var low: float = minf(high + course_high, 0.98)
			var out: Vector3 = plane.basis.y * 0.012
			by.quad(
				_on(rows, columns, left, high) + out, _on(rows, columns, left + wide, high) + out,
				_on(rows, columns, left + wide, low) + out, _on(rows, columns, left, low) + out
			)
		by.ash = dust
		if by.rng.randf() < 0.6:
			by.tint = slipped
			by.box(
				_on(rows, columns, from.x, minf(from.y + courses * 0.08 + 0.12, 0.97))
				+ plane.basis.y * 0.03, Vector3(GONE.x, 0.014, GONE.y * 1.3),
				plane.basis * Basis(Vector3.UP, by.rng.randf_range(-0.7, 0.7)), KitMesh.Cut.SHARP
			)
	by.tint = slipped


## The point of a slope at these shares of its way along and down.
static func _on(rows: Array[PackedVector3Array], columns: int, x: float, y: float) -> Vector3:
	var column: int = mini(int(x * columns), columns - 1)
	var row: int = mini(int(y * (rows.size() - 1)), rows.size() - 2)
	var over: Vector2 = Vector2(x * columns - column, y * (rows.size() - 1) - row)
	return rows[row][column].lerp(rows[row][column + 1], over.x).lerp(
		rows[row + 1][column].lerp(rows[row + 1][column + 1], over.x), over.y
	)
