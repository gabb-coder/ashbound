class_name SceneryViewSettings
extends Resource
## How far off the scenery is drawn and in what detail, on the desktop and in
## a browser, and how far ahead of a traveller it is made. What each figure of
## the scatter does by itself is in ScatterKit. Distances are metres.

## Whoever shows a place waits for everything in this group: each says with
## is_ready_round() whether all of it is drawn there. This and the layer stand
## here, and not in the SceneryView, because what it draws with needs them:
## scripts that need a constant of each other are never let go at the end.
const READY_GROUP: StringName = &"view_ready"
## All scenery is drawn on this layer alone, so that a light with shadows of
## its own can leave it out.
const RENDER_LAYER: int = 1 << 11
## The places of the level that are drawn. Each makes one small piece of what
## can be seen of it from afar when it is asked to with step_plain().
const LEVEL_GROUP: StringName = &"level_places"
## Whoever lays something over the whole world is in this group and says with
## cover_share() how much of it is hidden, 0 to 1.
const COVER_GROUP: StringName = &"world_cover"

@export_group("Travel")
## How far the eye moves between two looks at what is needed: of what is
## strewn about, no more than half of `least_slack`, or something would be
## missing before it is looked for; and of the places.
@export var look_every: float = 2.0
@export var look_for_places_every: float = 16.0
## The land is gone through square by square only when the eye has moved this
## far, m.
@export var search_every: float = 24.0
## What lies in a square is worked out this much before it may be drawn, m:
## that of a wooded one takes some tenths of a second.
@export var list_ahead: float = 16.0
## What is drawn by the thousand is gathered this share of its reach further
## out than it is drawn, within these bounds. Half of it may be walked before
## it is gathered anew.
@export_range(0.0, 1.0) var slack_share: float = 0.1
@export var least_slack: float = 6.0
@export var most_slack: float = 24.0
## Of what is drawn as far as `far_to` and beyond, m: there it is a small share
## of all, and gathering that is much work.
@export var far_slack: float = 60.0
## What reaches further than this lies in several parts round the eye, so that
## those behind it are not drawn. So does what lies thickly.
@export var parts_from: float = 100.0
## Half the side of the part in the middle, at least: a part of a ScatterTile.
@export var least_hub: float = 16.0
## Room for this many more than there are, as a share, whenever a buffer has to
## grow.
@export var spare_room: float = 0.5

## A browser draws the far figures of the scatter only to this share of their
## reach: woods and boulders afar are half of all the triangles there are.
@export_range(0.1, 1.0) var web_far_share: float = 0.7

## Plants that reach further than this do not begin to thin out before, m.
@export var dense_to: float = 28.0

@export_group("Turns")
## All that is seen nearer than the first of these is made before anything
## further off, then what is nearer than the second, and so on, m; what is
## beyond the last comes at the end. The world is not shown before the first is
## done (GroundVeil).
@export var turns: PackedFloat32Array = [100.0, 250.0, 600.0, 1500.0]
## Right after the first of them what is large on the screen is made as far off
## as this, m, before bushes and stones and the inside of houses: a house at
## 500 m is larger than a bush at 100.
## The places beyond, as far as there are any, follow the second of `turns`.
@export var large_turns: PackedFloat32Array = [250.0, 600.0]
## Whoever has all that is large finds the nearest of it made this much further
## off than the first of those, m: some seconds of running.
@export var large_ahead: float = 50.0

@export_group("Time")
## Spent on scenery in a frame while there is any to make, ms, on the desktop
## and in a browser: the ground before it may take all that is meant for both
## for as long as some of it is missing.
@export var least_time: float = 0.5
@export var web_least_time: float = 1.0
## The same while something is missing that should be seen already and is near
## (`turns`): the camera was put elsewhere, to watch another player.
@export var hurry_time: float = 4.0
@export var web_hurry_time: float = 3.0
## Behind the darkness, once all is there that it waits for, so much more goes
## into what is large and further off before it lifts, ms in all.
@export var ahead_time: float = 100.0
## In a frame that is hidden at least to this share (COVER_GROUP: the darkness
## as it lifts, a chapter's first words), and in one behind the open menu, ms.
@export_range(0.0, 1.0) var dark_share: float = 0.3
@export var dark_time: float = 10.0
@export var menu_time: float = 5.0
## After that, until all that is large is there, the time in a frame grows up to
## that for hurrying, for as long as the frames do not get longer by it.
@export var spare_time: SpareTimeSettings = preload(
	"res://src/world/scenery/view/default_spare_time.tres"
)
## What is strewn about is gathered from this many squares in one go.
@export var squares_at_once: int = 48

@export_group("Coming late")
## What was not there when the world was shown, a tree or the plain mesh of a
## place, comes up out of the ground in this time, s.
@export var rise_seconds: float = 1.2

@export_group("Shadows")
## Over the last metres in which a thing of the scatter casts a shadow it
## shrinks away.
@export var shadow_shrink: float = 10.0
## How far off a place casts one, and one of the small ones.
@export var place_shadow_to: float = 200.0
@export var web_place_shadow_to: float = 130.0
@export var small_shadow_to: float = 100.0
@export var web_small_shadow_to: float = 60.0

@export_group("Places")
## A place is drawn in full as near as this and in one plain mesh beyond.
@export var near_to: float = 220.0
@export var web_near_to: float = 135.0
## Its full mesh is begun this much earlier, and let go of this much later.
@export var join_ahead: float = 60.0
@export var keep_behind: float = 120.0
## Its plain mesh is drawn this far, and has about so many triangles at most.
@export var far_to: float = 1500.0
@export var far_triangles: int = 300
## The squares are joined anew once so many more places stand in them, or when
## there is nothing else to do.
@export var join_at_once: int = 8
## In a square of the land that is all beyond this each place is only an outline
## of about so many triangles (FarPlaces, FarOutline): what else it has is as
## small as a dot of the screen there.
@export var coarse_from: float = 400.0
@export var coarse_triangles: int = 120
## The places are looked for this much further than they are drawn: more than
## `look_for_places_every`.
@export var find_ahead: float = 32.0
## Nothing of a place is further from its middle than this.
@export var place_reach: float = 32.0

@export_group("Small places")
## A trunk, three boulders, a wheel: drawn in full as near as this, and as one
## block for each thing that is solid beyond.
@export var small_near_to: float = 140.0
@export var web_small_near_to: float = 100.0
@export var small_far_to: float = 400.0
## Nearer than this there is a block for each thing that is solid, beyond it
## the few that stand for each piece as it is seen from afar.
@export var small_further_from: float = 200.0
## Whatever covers less of the sky than this has no block, nearer and further
## off, m2: less than two dots of the screen each way.
@export var small_least: float = 0.1
@export var small_least_further: float = 0.35
## The blocks begin this much nearer, so that nothing is missing for a moment.
@export var small_overlap: float = 8.0
@export var small_shrink: float = 30.0

@export_group("Lines")
@export var lines: LineViewSettings = preload(
	"res://src/world/scenery/view/default_line_view.tres"
)

@export_group("Skyline")
## Beyond the places' plain meshes only the tallest things of each are drawn,
## as blocks, this many of each and this far.
@export var skyline_to: float = 2500.0
@export var skyline_blocks: int = 3
## None of them covers less of the sky than this, m2: it would be less than half
## a dot of the screen wide.
@export var skyline_least: float = 1.0
@export var skyline_shrink: float = 120.0
## A block is this much thinner on each side than what it stands for, m: across
## it alone, or sky would show between those that lie one on the other.
@export var block_inset: float = 0.04
## What a block of each surface looks like (SurfaceMaterial.id), on masonry;
## alpha is how burnt it is.
@export var block_tints: Dictionary[StringName, Color] = {}
@export var other_tint: Color = Color(0.8, 0.77, 0.72, 0.0)

@export_group("First sight")
## Frames in which everything new to the graphics card is drawn once, while
## nobody can see it.
@export var warm_frames: int = 3
## Behind the darkness nothing is drawn until all is there, and then so many
## frames before it lifts.
@export var settle_frames: int = 3
## How far before the eye the new things are drawn once, and how large.
@export var warm_distance: float = 1.5
@export var warm_size: float = 0.02


## Past this places are made and shown square by square, m (FarPlaces).
func by_square_from() -> float:
	return large_turns[-1]


## Whatever is nearer than this is there when the world is shown, m.
func first_sight() -> float:
	return turns[0]


func least_usec(is_late: bool, in_browser: bool) -> int:
	var spent: float = web_least_time if in_browser else least_time
	if is_late:
		spent = web_hurry_time if in_browser else hurry_time
	return roundi(spent * 1000.0)


func near_reach(is_small: bool, in_browser: bool) -> float:
	if is_small:
		return web_small_near_to if in_browser else small_near_to
	return web_near_to if in_browser else near_to


func shadow_reach(is_small: bool, in_browser: bool) -> float:
	if is_small:
		return web_small_shadow_to if in_browser else small_shadow_to
	return web_place_shadow_to if in_browser else place_shadow_to


## How much further out than `reach` things are gathered that are drawn so far.
func slack_for(reach: float) -> float:
	if reach >= far_to:
		return far_slack
	return clampf(reach * slack_share, least_slack, most_slack)
