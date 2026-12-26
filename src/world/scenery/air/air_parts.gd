class_name AirParts
extends RefCounted
## The shapes of what the wind moves: a piece of the kit taken apart, a sheet
## of iron, a line with rags. As surface arrays by the vertex contract of
## scenery_surface.gdshader, so that they are drawn with the kit's materials.

const CORNERS: int = 3
## What lies further back than this belongs to the pump's tail, m.
const TAIL_FROM: float = -0.55
const SHEET: Vector2 = Vector2(0.86, 2.7)
const SHEET_CURL: float = 0.05
## A line hangs through by this share of its length, in so many pieces.
const SAG: float = 0.055
const LINE_PIECES: int = 12
const ROPE: float = 0.011
## Where along the line they are tied: what is left of more.
const RAGS: Array[float] = [0.09, 0.17, 0.52, 0.79]
const RAG_ROWS: int = 5
const RAG_COLUMNS: int = 4
## What work cloth of no colour looks like after a year out here.
const RAG_TINTS: Array[Color] = [
	Color(0.34, 0.32, 0.30), Color(0.25, 0.25, 0.27), Color(0.38, 0.30, 0.24),
]


static func mesh(arrays: Array, id: StringName) -> ArrayMesh:
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.surface_set_material(0, SceneryMaterials.of(id))
	return made


## The triangles of `arrays` that lie wholly before (`is_front`) or not
## before `z`.
static func half(arrays: Array, z: float, is_front: bool) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept: PackedInt32Array = PackedInt32Array()
	for first: int in range(0, indices.size(), CORNERS):
		var corners: PackedInt32Array = indices.slice(first, first + CORNERS)
		var back: float = minf(minf(points[corners[0]].z, points[corners[1]].z), points[corners[2]].z)
		if (back >= z) == is_front:
			kept.append_array(corners)
	var made: Array = arrays.duplicate()
	made[Mesh.ARRAY_INDEX] = kept
	return made


## An iron sheet that lies from its hinge (the origin) down along +z.
static func sheet(like: SceneryPiece) -> Dictionary[StringName, Array]:
	var work: KitWork = KitWork.new(like, true, true)
	var frame: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.03, SHEET.y * 0.5))
	KitRoof.sheet(work, frame, SHEET, SHEET_CURL)
	return work.arrays()


## A line from the origin to `long` m along x with rags tied to it.
static func line(like: SceneryPiece, long: float) -> Dictionary[StringName, Array]:
	var work: KitWork = KitWork.new(like, true, true)
	for piece: int in LINE_PIECES:
		work.pole(
			line_at(float(piece) / LINE_PIECES, long), line_at(float(piece + 1) / LINE_PIECES, long),
			ROPE, ROPE, Vector2(0.15, 0.15), false, SceneryMaterials.TIMBER, 4
		)
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	by.ash = 0.0
	for from: float in RAGS:
		var wide: float = by.rng.randf_range(0.18, 0.75) / long
		var deep: float = by.rng.randf_range(0.4, 1.25)
		by.tint = RAG_TINTS[by.rng.randi() % RAG_TINTS.size()] * by.rng.randf_range(0.75, 1.0)
		var rows: Array[PackedVector3Array] = []
		for row: int in RAG_ROWS:
			var down: float = float(row) / (RAG_ROWS - 1)
			var points: PackedVector3Array = PackedVector3Array()
			for column: int in RAG_COLUMNS:
				var across: float = float(column) / (RAG_COLUMNS - 1)
				var torn: float = by.rng.randf_range(0.6, 1.1) if row == RAG_ROWS - 1 else 1.0
				var drawn_in: float = lerpf(across, 0.5, 0.35 * down * down)
				points.append(
					line_at(from + drawn_in * wide, long)
					+ Vector3(0.0, -down * deep * torn, 0.035 * sin(across * 9.0 + down * 3.0))
				)
			rows.append(points)
		by.skin(rows, true, [0.1, 0.05, 0.1, 0.25, 0.6])
	return work.arrays()


## Where the line is `share` of the way along it.
static func line_at(share: float, long: float) -> Vector3:
	return Vector3(share * long, -4.0 * SAG * long * share * (1.0 - share), 0.0)


## How far a point of it may go, m: the line swings about its two ends, a rag
## about the line.
static func line_free(at: Vector3, long: float) -> float:
	var hung: float = -line_at(at.x / long, long).y
	return maxf(hung, 0.0) * 0.6 + maxf(-hung - at.y - ROPE * 2.0, 0.0)
