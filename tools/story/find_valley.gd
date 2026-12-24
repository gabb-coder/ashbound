extends Node
## Looks through seeds for a valley the story can be played in: a hillside
## some 800 m north-west of the yard for the farm, with somewhere above it to
## shoot down from; a gully about 600 m further north for the kennels; a top
## about 1.1 km north-east for High Ear, from which the yard is in sight; and
## gentle ground all the way round. Prints the best, with the levelled places
## fitted to each. The one chosen is in src/world/sites/story_sites.tres.
##
##   godot --headless --path . res://tools/story/find_valley.tscn -- \
##       --from=1 --to=3000 --keep=40
##   ... -- --only=16,71 --full      these alone, with a line of Standing Men
##                                   for each leg
##
## The whole of it is a search: it proves nothing about how the walk feels.
## tests/manual/valley_walk.sh does more of that.

const Search: GDScript = preload("res://tools/story/valley_search.gd")
const Fit: GDScript = preload("res://tools/story/valley_fit.gd")
const Route: GDScript = preload("res://tools/story/valley_route.gd")
const Line: GDScript = preload("res://tools/story/valley_line.gd")

var _options: Dictionary[String, String] = {"from": "1", "to": "500", "keep": "20"}


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
	var seeds: Array = range(int(_options["from"]), int(_options["to"]) + 1)
	if _options.has("only"):
		seeds = Array(_options["only"].split(",")).map(func(text: String) -> int: return int(text))
	var found: Array[Search.Valley] = []
	for ground_seed: int in seeds:
		var valley: Search.Valley = Search.new(ground_seed).search()
		if valley != null:
			found.append(valley)
	print("%d of %d seeds have all the places" % [found.size(), seeds.size()])
	found.sort_custom(_is_better)
	var fits: Array = []
	for valley: Search.Valley in found.slice(0, int(_options["keep"])):
		var fit: Fit = Fit.new(valley)
		if fit.fault != "":
			print("seed %d: %s" % [valley.ground_seed, fit.fault])
			continue
		valley.score += fit.score()
		fits.append([valley, fit])
	fits.sort_custom(func(a: Array, b: Array) -> bool: return _is_better(a[0], b[0]))
	for pair: Array in fits:
		_tell(pair[0], pair[1])
	get_tree().quit()


func _tell(valley: Search.Valley, fit: Fit) -> void:
	print("SEED %d  score %.1f %s  farm in sight from the overlook %d/25" % [
		valley.ground_seed, valley.score, valley.parts, fit.farm_in_sight])
	for stamp: SiteStamp in fit.layout.stamps:
		print("  %s at %s run %s level %.1f radius %.0f blend %.0f, steep %.0f %%" % [
			stamp.id, stamp.centre, stamp.run, stamp.level, stamp.inner_radius, stamp.blend,
			Fit.steep_share(fit.ground.natural, stamp) * 100.0])
	print("  overlook %s, %.0f m from the farm and %.1f m above it" % [
		valley.overlook, valley.overlook.distance_to(valley.farm),
		fit.on_ground(valley.overlook, 0.0).y - fit.on_ground(valley.farm, 0.0).y])
	var line: Line = Line.new(fit.ground, fit.route)
	for leg_name: String in fit.legs:
		var leg: Route.Leg = fit.legs[leg_name]
		print("  %-6s %4.0f m, up %3.0f, down %3.0f, steepest %2.0f, over 20 degrees %2.0f %%" % [
			leg_name, leg.length, leg.climbed, leg.dropped, leg.steepest, leg.steep_share * 100.0])
		if _options.has("full"):
			print("         men: ", line.along(leg.points))


static func _is_better(a: Search.Valley, b: Search.Valley) -> bool:
	return a.score > b.score
