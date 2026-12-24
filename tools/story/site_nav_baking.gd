class_name SiteNavBaking
extends RefCounted
## Bakes a SiteNav, all at once (bake_site_nav.gd; tests).

const WELD_HEIGHT: float = 0.5

## Ground that hangs together with nothing (roofs, wall tops, the inside of a
## shut barn) is dropped: a noise there is looked for on the ground beside it.


## The ground in the square `half` m each way from `middle` (canonical, whole
## metres) of `land`, with the still bodies of `solids`, whose own (0, 0, 0)
## lies at `middle`.
static func bake(
	land: TerrainGenerator, middle: Vector3, half: int, solids: Node3D, settings: NavBakeSettings
) -> SiteNav:
	var source: NavigationMeshSourceGeometryData3D = gather(land, middle, half, solids)
	var height: float = 400.0
	var bounds: AABB = AABB(
		Vector3(-half, -height * 0.5, -half), Vector3(2.0 * half, height, 2.0 * half)
	)
	var mesh: NavigationMesh = NavSource.new_mesh(settings, bounds)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	_weld(mesh)
	_keep_largest(mesh)
	mesh.filter_baking_aabb = AABB()
	var made: SiteNav = SiteNav.new()
	made.origin = middle
	made.mesh = mesh
	made.ground_seed = land.ground_seed
	made.land_hash = SiteLayout.hash_of(land.layout)
	made.source_hash = NavSource.hash_of(source)
	return made


## What bake() bakes from.
static func gather(
	land: TerrainGenerator, middle: Vector3, half: int, solids: Node3D
) -> NavigationMeshSourceGeometryData3D:
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavSource.add_land(source, land, middle, half)
	if solids != null:
		NavSource.add_solids(source, solids)
	return source


## Makes one corner of those the map cannot tell apart, in one cell of the
## ground within WELD_HEIGHT, and drops the slivers between them. The baker
## leaves some, and a map asked to join more than two edges there complains.
static func _weld(mesh: NavigationMesh) -> void:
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


## Leaves in `mesh` only the largest piece of ground that hangs together.
static func _keep_largest(mesh: NavigationMesh) -> void:
	var count: int = mesh.get_polygon_count()
	var piece_of: PackedInt32Array = PackedInt32Array()
	piece_of.resize(count)
	piece_of.fill(-1)
	var by_edge: Dictionary[Vector2i, PackedInt32Array] = {}
	for index: int in count:
		for edge: Vector2i in _edges(mesh.get_polygon(index)):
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
			area += _area(mesh, at)
			for edge: Vector2i in _edges(mesh.get_polygon(at)):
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


static func _edges(polygon: PackedInt32Array) -> Array[Vector2i]:
	var edges: Array[Vector2i] = []
	for index: int in polygon.size():
		var a: int = polygon[index]
		var b: int = polygon[(index + 1) % polygon.size()]
		edges.append(Vector2i(mini(a, b), maxi(a, b)))
	return edges


## m², as seen from above.
static func _area(mesh: NavigationMesh, index: int) -> float:
	var corners: PackedVector3Array = mesh.get_vertices()
	var polygon: PackedInt32Array = mesh.get_polygon(index)
	var twice: float = 0.0
	for corner: int in polygon.size():
		var a: Vector3 = corners[polygon[corner]]
		var b: Vector3 = corners[polygon[(corner + 1) % polygon.size()]]
		twice += a.x * b.z - b.x * a.z
	return absf(twice) * 0.5
