extends SceneTree
## Lays out what somebody has put down by hand along the story's valley road
## and round Cold Acre, and writes it down:
##
##   godot --headless --path . -s tools/story/lay_fields.gd
##
## The lists are road_things.gd and farm_things.gd: a wall is a line there, a
## cart a spot. Here each length of wall gets the slope of the ground under
## it. Run it again whenever a list, a recipe in one or the land changes, and
## then bake_site_nav.gd, since the farm's animals know its fields by heart.

const LAYER: String = "res://tools/story/fields_layer.gd"
const SITES: String = "res://src/world/sites/story_sites.tres"
const TERRAIN: String = "res://src/world/default_terrain.tres"
## By list: what it becomes, where its own (0, 0) is (canonical x and z) and
## whether it is of the plan of the land.
const LISTS: Dictionary[String, Array] = {
	"res://tools/story/road_things.gd": [
		"res://src/world/story/fields/valley_road.tres", Vector2.ZERO, true,
	],
	"res://tools/story/farm_things.gd": [
		"res://src/world/story/fields/cold_acre_fields.tres", Vector2(-620.0, -600.0),
		false,
	],
}


func _initialize() -> void:
	# As in bake_site_nav.gd: nothing that names an autoload before.
	await process_frame
	var failed: int = 0
	for list: String in LISTS:
		var layer: RefCounted = load(LAYER).new(load(TERRAIN), load(SITES), LISTS[list][1])
		layer.is_planned = LISTS[list][2]
		load(list).lay(layer)
		failed += int(layer.write(LISTS[list][0]) != OK)
	quit(failed)
