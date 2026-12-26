extends SceneTree
## Bakes the walking map of one place of the story beforehand:
##
##   godot --headless --path . -s tools/story/bake_site_nav.gd -- \
##     --scene=res://src/world/story/cold_acre_solids.tscn \
##     --fields=res://src/world/story/fields/cold_acre_fields.tres \
##     --sites=res://src/world/sites/story_sites.tres --at=-620,-600 \
##     --half=112 --out=res://assets/story/nav/cold_acre.res
##
## --scene is the place's solids, its own (0, 0, 0) being the ground at --at
## (canonical x and z, whole metres). Left out, only the land is baked.
## --fields is what has been put down by hand round it (lay_fields.gd), its
## (0, 0) at --at as well.
## --sites is the SiteLayout of the land, whose seed it is; for land with no
## levelled places give --seed=N instead. --half is how far the map reaches
## each way, m. Run it again whenever the solids, the fields, the levelled
## places, the land or default_nav_bake.tres change; a test compares
## SiteNav.source_hash.

const BAKING: String = "res://tools/story/site_nav_baking.gd"


func _initialize() -> void:
	# The autoloads the scripts of a place name are there from the next frame:
	# nothing that names one may be loaded, or named here, before.
	await process_frame
	var given: Dictionary[String, String] = {}
	for argument: String in OS.get_cmdline_user_args():
		given[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	var has_land: bool = given.has("--seed") != given.has("--sites")
	if not (given.has("--at") and given.has("--out") and has_land):
		printerr("Needs --at=X,Z, --sites=res://....tres or --seed=N, and --out=res://....res")
		quit(1)
		return
	quit(load(BAKING).bake_as_asked(given, root))
