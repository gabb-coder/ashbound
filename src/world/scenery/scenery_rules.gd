class_name SceneryRules
extends Resource
## How the open land is filled: how many places there are and of which kinds,
## how thickly things stand and lie between them, which way the wind has blown
## the ash. Together with the ground and a SceneryLayout it decides all of it
## (SceneryPlan). Distances are metres, angles degrees.
##
## Every peer works it out for itself, so two peers with different values here
## walk through different worlds: raise SceneryPlan.VERSION with them.

@export_group("Worlds")
## What free roam and the story's valley have of their own.
@export var free_layout: SceneryLayout
@export var story_layout: SceneryLayout
## Their worn ways, the same as the TerrainView draws.
@export var free_ways: GroundWays
@export var story_ways: GroundWays

@export_group("Places")
## The land is cut into squares of this many chunks a side, with one place in
## each that has any.
@export var square_chunks: int = 3
## Share of the squares that are to have one. Where no spot suits its kind a
## square stays without.
@export_range(0.0, 1.0) var filled: float = 0.85
## How many spots are looked at for each, and how far from the middle of the
## square.
@export var tries: int = 24
@export var spot_reach: float = 64.0
## No place reaches further from its middle than this.
@export var site_radius: float = 12.0
## How far the ground under a place may rise and fall: for a kind that wishes
## for level ground, for one of those where no spot is that level, and for any
## other.
@export var level_relief: float = 1.3
@export var poor_relief: float = 2.2
@export var any_relief: float = 3.0
## Places that chance puts down keep this far from one that was put down by
## hand or stands in the ring round the yard, from middle to middle.
@export var clear_of_places: float = 90.0
## Nothing solid anywhere is higher over the ground under it than this. A round
## that flies higher asks nobody what stands below.
@export var highest: float = 20.0
@export var kinds: Array[SceneryKindRule] = []
## Which kind each square has: the squares are numbered `order_step` apart from
## one row to the next, and this list begins again at its end. So how often a
## kind is in it is how often it comes, and how far apart the same kind is
## depends on the two together: tests/test_scenery_sites.gd holds them to
## SceneryKindRule.apart. The story's leaves out what its valley has of its
## own.
@export var kind_order: Array[StringName] = []
@export var story_kind_order: Array[StringName] = []
@export var order_step: int = 9

@export_group("Outbuildings")
## The small buildings of the chunks whose square has its place elsewhere
## (SceneryRecipes.SMALL_KINDS): this share of those chunks gets one, at the
## best of so many spots, and on no ground that rises and falls more than
## this under it, m: less for one with a lintel to walk in under.
@export var outbuildings: Array[StringName] = []
@export_range(0.0, 1.0) var outbuilding_share: float = 0.6
@export var outbuilding_tries: int = 20
@export var outbuilding_relief: float = 3.4
@export var lintel_relief: float = 2.6
## A hillside is what one sees most of, and none of its spots is level enough
## for a house. There, one of these stands instead, which have small feet: at
## the best spot no steeper than is given here for its kind, degrees; and
## where all of it is steeper, the first of them. What is built goes down as
## far as KitWork.FOUNDATION, which bears no more than 25.
@export var hillside_kinds: Array[StringName] = []
@export var hillside_steepest: Dictionary[StringName, float] = {}
## A rise is a hill from this height over its foot on, m. What stands on one is
## between so many shares of its height up: on its shoulder.
@export var hill_least: float = 7.0
@export var shoulder: Vector2 = Vector2(0.6, 0.85)
## This share of the hills may have something on their very top, one of these;
## and this share a crag on their flank. None has two.
@export_range(0.0, 1.0) var top_share: float = 0.85
@export var hilltop_kinds: Array[StringName] = []
## Where a top stays bare, one of these stands on the shoulder next to it:
## tall and thin, so that no hill is empty against the sky.
@export var brow_kinds: Array[StringName] = []
@export_range(0.0, 1.0) var crag_share: float = 0.75
## A chunk that has a place already gets one too if there is a brow this much
## higher than the place, m: that lies in a dip, and is not seen from beyond.
@export var brow_over_place: float = 5.0
## None of these in the story's valley: whole roofs, which nobody would have
## left there, and what somebody could take for a lookout he is sent to.
@export var not_in_story: Array[StringName] = []
@export_group("Field walls")
## Share of the squares with a line that leads from nowhere to nowhere, left
## of fields nobody remembers, where no place has walls of its own; and how
## many of all lines were hedges, of which charred clumps and stumps are left.
@export_range(0.0, 1.0) var line_share: float = 0.6
@export_range(0.0, 1.0) var hedge_share: float = 0.3
## They start this far from their place and follow the contour this long.
@export var wall_start: float = 14.0
@export var wall_shortest: float = 55.0
@export var wall_longest: float = 120.0
## Shares of a wall that still stand whole (1.25 m), low (0.8 m) and as a line
## of rubble (0.3 m); the rest is open.
@export_range(0.0, 1.0) var wall_whole_share: float = 0.55
@export_range(0.0, 1.0) var wall_low_share: float = 0.15
@export_range(0.0, 1.0) var wall_rubble_share: float = 0.16
## Nobody has to walk further along a wall than this to a breach, m.
@export var wall_unbroken: float = 22.0
## A wall ends where the ground gets steeper than this.
@export_range(0.0, 90.0) var wall_steepest: float = 24.0

@export_group("Lines")
## The ropeways and tramways, in a layout that has any.
@export var lines: SceneryLineRules = preload(
	"res://src/world/scenery/lines/default_line_rules.tres"
)

@export_group("Between the places")
## From every point of the open land something at least this high stands
## within this distance. What stays clear goes before it.
@export var nothing_bare_within: float = 35.0
@export var least_height: float = 1.0
## What is put where that is not so: groups of the scatter's own figures, and
## now and then one of SceneryRecipes.SMALL_KINDS, at this share.
@export var groups: Array[SceneryGroup] = []
@export var small_kinds: Array[StringName] = []
@export_range(0.0, 1.0) var small_share: float = 0.2
## The same for what stands out against the sky: from everywhere something this
## high stands within this distance, of these groups if of nothing else.
@export var nothing_upright_within: float = 58.0
@export var least_upright: float = 4.0
@export var upright_groups: Array[SceneryGroup] = []
@export var scatter: Array[SceneryScatterRule] = []

@export_group("The lie of the land")
## Ground this far below the land 64 m round it is wholly a hollow, m.
@export var hollow_depth: float = 6.0
## Ground that falls this steeply the way the wind blows is wholly in the lee.
@export_range(0.0, 90.0) var lee_slope: float = 14.0
## Ground is under a crag where it rises this steeply above it: from there on
## a little, from there on wholly.
@export_range(0.0, 90.0) var crag_from: float = 15.0
@export_range(0.0, 90.0) var crag_full: float = 27.0
## How far up the slope a crag is looked for, m.
@export var crag_reach: float = 16.0
## Where the beds of the rock rise to, across the ground (x, z), and by how
## many degrees an outcrop may be turned from that: all of it is one rock.
@export var beds_toward: Vector2 = Vector2(-0.6, 0.8)
@export_range(0.0, 90.0) var beds_swing: float = 14.0

@export_group("Round the yard")
## Nothing that chance puts down is solid nearer to the edge of the pad.
@export var clear_of_pad: float = 6.0
## What has to stay free of what is only drawn on the yard's floor, whichever
## world is played. What is solid there is part of the level.
@export var yard_clear: Array[SceneryKeepClear] = []
## Within the boundary of the yard, x and z, m. The level floor goes on beyond.
@export var yard: Rect2 = Rect2(-100.0, -160.0, 204.0, 268.0)
## A worn way is this wide to either side of its middle, for what lies about.
@export var way_half: float = 1.8
## Nothing that chance puts down is solid nearer than this to the middle of a
## worn way of the open land, m: carts went there.
@export var clear_of_worn: float = 2.4

@export_group("Wind")
## Which way it blows, across the ground (x, z): ash lies on the far side of
## things, and trees lean that way.
@export var wind_toward: Vector2 = Vector2(0.97, 0.24)
@export var lean_least: float = 2.0
@export var lean_most: float = 6.0


## The layout of the world that is played on the ground of `ground_seed`.
func layout_of(is_story: bool, ground_seed: int) -> SceneryLayout:
	if is_story and story_layout != null and story_layout.fits(ground_seed):
		return story_layout
	return free_layout


## The kinds of the squares in the world of `layout`, as `kind_order`.
func order_in(layout: SceneryLayout) -> Array[StringName]:
	var is_story: bool = layout == story_layout and not story_kind_order.is_empty()
	return story_kind_order if is_story else kind_order


## Those of `kinds` that may stand in the world of `layout`.
func allowed_in(layout: SceneryLayout, from: Array[StringName]) -> Array[StringName]:
	if layout != story_layout:
		return from
	return from.filter(func(kind: StringName) -> bool: return not not_in_story.has(kind))


## The worn ways of the world played on `ground`, whichever scenery it has.
func worn_on(ground: TerrainGenerator) -> WornGround:
	var ways: GroundWays = free_ways if ground.layout == null else story_ways
	return ways.worn_on(ground) if ways != null else WornGround.new()


func rule_of(kind: StringName) -> SceneryKindRule:
	for rule: SceneryKindRule in kinds:
		if rule.kind == kind:
			return rule
	return null


## How far ground rises for each metre across at `degrees`. Rounded, for what
## stands where must not hang on the last bit of a tangent, which is not the
## same everywhere.
static func rise_at(degrees: float) -> float:
	return snappedf(tan(deg_to_rad(degrees)), 0.0001)
