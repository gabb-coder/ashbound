class_name NavClean
extends RefCounted
## Tidies a walking map after the baker: corners that lie on each other, ground
## that lies over other ground, and pieces nobody can get to (roofs, wall tops,
## the inside of a shut barn). A noise there is then looked for on the ground
## beside it.

const WELD_HEIGHT: float = 0.5


## All of it, in order. Needs nothing but `mesh`, so any thread may do it.
static func clean(mesh: NavigationMesh) -> void:
	weld(mesh)
	untangle(mesh)
	keep_largest(mesh)


## Makes one corner of those the map cannot tell apart, in one cell of the
## ground within WELD_HEIGHT, and drops the slivers between them. The baker
## leaves some, and a map asked to join more than two edges there complains.
static func weld(mesh: NavigationMesh) -> void:
	var corners: PackedVector3Array = mesh.get_vertices()
	var first: Dictionary[Vector2i, PackedInt32Array] = {}
	var kept: PackedInt32Array = PackedInt32Array()
	for index: int in corners.size():
		var at: Vector3 = corners[index]
		var cell: Vector2i = Vector2i((Vector2(at.x, at.z) / mesh.cell_size).floor())
		var here: PackedInt32Array = first.get(cell, PackedInt32Array())
		var same: int = index
		for other: int in here:
			if absf(corners[other].y - at.y) < WELD_HEIGHT:
				same = other
				break
		if same == index:
			here.append(index)
			first[cell] = here
		kept.append(same)
	var polygons: Array[PackedInt32Array] = []
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = PackedInt32Array()
		for corner: int in mesh.get_polygon(index):
			if not polygon.has(kept[corner]):
				polygon.append(kept[corner])
		if polygon.size() >= 3:
			polygons.append(polygon)
	mesh.clear_polygons()
	for polygon: PackedInt32Array in polygons:
		mesh.add_polygon(polygon)


## Takes out what still lies over its neighbours once corners are welded: no
## edge is left between more than two polygons. The one with the most such
## edges goes first, of those the smallest.
static func untangle(mesh: NavigationMesh) -> void:
	var polygons: Array[PackedInt32Array] = []
	for index: int in mesh.get_polygon_count():
		polygons.append(mesh.get_polygon(index))
	while true:
		var sharing: Dictionary[Vector2i, int] = {}
		for polygon: PackedInt32Array in polygons:
			for edge: Vector2i in edges_of(polygon):
				sharing[edge] = sharing.get(edge, 0) + 1
		var worst: int = -1
		var worst_edges: int = 0
		for index: int in polygons.size():
			var over: int = edges_of(polygons[index]).filter(
				func(edge: Vector2i) -> bool: return sharing[edge] > 2).size()
			var is_smaller: bool = over > 0 and over == worst_edges and (
				_area(mesh, polygons[index]) < _area(mesh, polygons[worst]))
			if over > worst_edges or is_smaller:
				worst = index
				worst_edges = over
		if worst < 0:
			break
		polygons.remove_at(worst)
	mesh.clear_polygons()
	for polygon: PackedInt32Array in polygons:
		mesh.add_polygon(polygon)


## Leaves in `mesh` only the largest piece of ground that hangs together.
static func keep_largest(mesh: NavigationMesh) -> void:
	var count: int = mesh.get_polygon_count()
	var piece_of: PackedInt32Array = PackedInt32Array()
	piece_of.resize(count)
	piece_of.fill(-1)
	var by_edge: Dictionary[Vector2i, PackedInt32Array] = {}
	for index: int in count:
		for edge: Vector2i in edges_of(mesh.get_polygon(index)):
			var sharing: PackedInt32Array = by_edge.get(edge, PackedInt32Array())
			sharing.append(index)
			by_edge[edge] = sharing
	var areas: PackedFloat32Array = PackedFloat32Array()
	for start: int in count:
		if piece_of[start] >= 0:
			continue
		var area: float = 0.0
		var open: PackedInt32Array = PackedInt32Array([start])
		piece_of[start] = areas.size()
		while not open.is_empty():
			var at: int = open[-1]
			open.remove_at(open.size() - 1)
			area += _area(mesh, mesh.get_polygon(at))
			for edge: Vector2i in edges_of(mesh.get_polygon(at)):
				for next: int in by_edge[edge]:
					if piece_of[next] < 0:
						piece_of[next] = areas.size()
						open.append(next)
		areas.append(area)
	var largest: int = 0
	for piece: int in areas.size():
		if areas[piece] > areas[largest]:
			largest = piece
	_keep_piece(mesh, piece_of, largest)


## Leaves the polygons of piece `kept`, and only the corners they use.
static func _keep_piece(mesh: NavigationMesh, piece_of: PackedInt32Array, kept: int) -> void:
	var old: PackedVector3Array = mesh.get_vertices()
	var moved: Dictionary[int, int] = {}
	var corners: PackedVector3Array = PackedVector3Array()
	var polygons: Array[PackedInt32Array] = []
	for index: int in piece_of.size():
		if piece_of[index] != kept:
			continue
		var polygon: PackedInt32Array = PackedInt32Array()
		for corner: int in mesh.get_polygon(index):
			if not moved.has(corner):
				moved[corner] = corners.size()
				corners.append(old[corner])
			polygon.append(moved[corner])
		polygons.append(polygon)
	mesh.clear_polygons()
	mesh.set_vertices(corners)
	for polygon: PackedInt32Array in polygons:
		mesh.add_polygon(polygon)


## The edges of `polygon`, each with the lower corner first.
static func edges_of(polygon: PackedInt32Array) -> Array[Vector2i]:
	var edges: Array[Vector2i] = []
	for index: int in polygon.size():
		var a: int = polygon[index]
		var b: int = polygon[(index + 1) % polygon.size()]
		edges.append(Vector2i(mini(a, b), maxi(a, b)))
	return edges


## m², as seen from above.
static func _area(mesh: NavigationMesh, polygon: PackedInt32Array) -> float:
	var corners: PackedVector3Array = mesh.get_vertices()
	var twice: float = 0.0
	for corner: int in polygon.size():
		var a: Vector3 = corners[polygon[corner]]
		var b: Vector3 = corners[polygon[(corner + 1) % polygon.size()]]
		twice += a.x * b.z - b.x * a.z
	return absf(twice) * 0.5
