extends SceneTree
## Bakes the walking map of one place of the story beforehand:
##
##   godot --headless --path . -s tools/story/bake_site_nav.gd -- \
##     --scene=res://src/world/story/cold_acre.tscn --seed=77 --at=600,-500 \
##     --half=80 --out=res://assets/story/nav/cold_acre.res
##
## --scene is the place's solids, its own (0, 0, 0) being the ground at --at
## (canonical x and z, whole metres). Left out, only the land is baked. --half
## is how far the map reaches each way, m. Run it again whenever the solids,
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
	if not (given.has("--at") and given.has("--out") and given.has("--seed")):
		printerr("Needs --at=X,Z --seed=N --out=res://....res; see the top of this script")
		quit(1)
		return
	quit(_bake(given))


func _bake(given: Dictionary[String, String]) -> int:
	var land: TerrainGenerator = TerrainGenerator.new(load(TERRAIN), int(given["--seed"]))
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
