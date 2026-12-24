extends SceneTree
## Bakes the walking map of one place of the story beforehand:
##
##   godot --headless --path . -s tools/story/bake_site_nav.gd -- \
##     --scene=res://src/world/story/cold_acre_solids.tscn \
##     --sites=res://src/world/sites/story_sites.tres --at=-620,-600 \
##     --half=80 --out=res://assets/story/nav/cold_acre.res
##
## --scene is the place's solids, its own (0, 0, 0) being the ground at --at
## (canonical x and z, whole metres). Left out, only the land is baked.
## --sites is the SiteLayout of the land, whose seed it is; for land with no
## levelled places give --seed=N instead. --half is how far the map reaches
## each way, m. Run it again whenever the solids, the levelled places,
## the land or default_nav_bake.tres change; a test compares
## SiteNav.source_hash.

const SETTINGS: String = "res://src/world/default_nav_bake.tres"
const TERRAIN: String = "res://src/world/default_terrain.tres"


func _initialize() -> void:
	# The autoloads the scripts of a place name are there from the next frame.
	await process_frame
	var given: Dictionary[String, String] = {}
	for argument: String in OS.get_cmdline_user_args():
		given[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	var has_land: bool = given.has("--seed") != given.has("--sites")
	if not (given.has("--at") and given.has("--out") and has_land):
		printerr("Needs --at=X,Z, --sites=res://....tres or --seed=N, and --out=res://....res")
		quit(1)
		return
	quit(_bake(given))


func _bake(given: Dictionary[String, String]) -> int:
	var sites: SiteLayout = load(given["--sites"]) if given.has("--sites") else null
	var ground_seed: int = sites.world_seed if sites != null else int(given["--seed"])
	var land: TerrainGenerator = TerrainGenerator.new(load(TERRAIN), ground_seed, sites)
	var at: PackedFloat64Array = given["--at"].split_floats(",")
	var middle: Vector3 = Vector3(at[0], land.ground_height(at[0], at[1]), at[1])
	var solids: Node3D = null
	if given.has("--scene"):
		solids = (load(given["--scene"]) as PackedScene).instantiate()
		root.add_child(solids)
	var started: int = Time.get_ticks_msec()
	var made: SiteNav = load("res://tools/story/site_nav_baking.gd").bake(
		land, middle, int(given.get("--half", "80")), solids, load(SETTINGS)
	)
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
