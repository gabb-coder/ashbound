class_name SiteNavBaking
extends RefCounted
## Bakes a SiteNav, all at once (bake_site_nav.gd; tests).

const SETTINGS: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")


## Bakes and writes what the command line of bake_site_nav.gd asks for, with
## the place's solids under `root` meanwhile. Returns the exit code.
static func bake_as_asked(given: Dictionary[String, String], root: Node) -> int:
	var sites: SiteLayout = load(given["--sites"]) if given.has("--sites") else null
	var ground_seed: int = sites.world_seed if sites != null else int(given["--seed"])
	var land: TerrainGenerator = TerrainGenerator.new(TERRAIN, ground_seed, sites)
	var at: PackedFloat64Array = given["--at"].split_floats(",")
	var middle: Vector3 = Vector3(at[0], land.ground_height(at[0], at[1]), at[1])
	var solids: Node3D = null
	if given.has("--scene"):
		solids = (load(given["--scene"]) as PackedScene).instantiate()
		root.add_child(solids)
	if given.has("--fields"):
		if solids == null:
			solids = Node3D.new()
		add_fields(solids, load(given["--fields"]), land, middle)
	var started: int = Time.get_ticks_msec()
	var made: SiteNav = bake(land, middle, int(given.get("--half", "80")), solids, SETTINGS)
	DirAccess.make_dir_recursive_absolute(given["--out"].get_base_dir())
	var error: int = ResourceSaver.save(made, given["--out"], ResourceSaver.FLAG_COMPRESS)
	print("site_nav: %d polygons, %d corners, %d ms, %d bytes, hash %d, error %d" % [
		made.mesh.get_polygon_count(), made.mesh.get_vertices().size(),
		Time.get_ticks_msec() - started, FileAccess.get_file_as_bytes(given["--out"]).size(),
		made.source_hash, error,
	])
	if solids != null:
		solids.free()
	return error


## Adds to `solids` whatever is solid of `fields`, a place's surroundings laid
## out by hand (SceneryPlace), whose own (0, 0, 0) lies at `middle` too. They
## stand on the slopes of `land` as they do in the game, where it is streamed.
static func add_fields(
	solids: Node3D, fields: SceneryArrangement, land: TerrainGenerator, middle: Vector3
) -> void:
	var on_ground: Callable = func(x: float, z: float) -> float:
		return land.ground_height(middle.x + x, middle.z + z) - middle.y
	var boxes: Array[ScenerySolid] = []
	for piece: SceneryPiece in fields.pieces(on_ground):
		boxes.append_array(SceneryKit.solids(piece))
	for body: StaticBody3D in SceneryBodies.make(SolidJoin.joined(boxes)):
		solids.add_child(body)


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
	NavClean.weld(mesh)
	NavClean.untangle(mesh)
	NavClean.keep_largest(mesh)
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
