class_name SceneryScatterRule
extends Resource
## How thickly one sort of thing lies or stands about, and where. It comes in
## patches: crowded inside them, thin between. The lie of the land moves the
## patches: woods stand in hollows and in the lee, boulders lie under crags.

## The figures it is made up of (ScatterKit.figures()), all of one layer, each
## as likely as the next.
@export var figures: Array[StringName] = []

@export_group("Patches")
## Rules with the same number here have their patches in the same places, so
## that stumps lie in the woods and stones round the boulders.
@export var patches: int = 0
## How wide a patch is, m.
@export var patch: float = 40.0
## Share of level ground that is in one.
@export_range(0.0, 1.0) var patch_share: float = 0.35
## How many stand on a hectare (100 m × 100 m) inside a patch and outside.
@export var inside_per_ha: float = 100.0
@export var outside_per_ha: float = 10.0
## How softly a patch ends: 0 for a hard edge, 1 for none to be seen.
@export_range(0.0, 1.0) var edge: float = 0.2
## How much a hollow, the lee of a hill and the foot of a crag count towards
## being in a patch: at 1 all of such ground is in one, below 0 it is avoided.
@export_range(-1.0, 1.0) var to_hollow: float = 0.0
@export_range(-1.0, 1.0) var to_lee: float = 0.0
@export_range(-1.0, 1.0) var to_crag: float = 0.0
## The same for ground where the soil is thin (GroundPatches.stony).
@export_range(-1.0, 1.0) var to_stony: float = 0.0

@export_group("Beside other things")
## At the feet of what the scatter has of these layers, and along both sides
## of a worn way where &"ways" is among them (SceneryVerges), there are so many
## more each, up to this far off, m, most of them on the side the wind blows
## to.
@export var beside: Array[StringName] = []
@export var beside_each: float = 0.0
@export var beside_reach: float = 2.5

@export_group("Which ones")
## The smallest and the largest that come, 1 to ScatterKit.SIZES.
@export_range(1, 5) var smallest: int = 1
@export_range(1, 5) var largest: int = 5
## Its size is the smallest of so many draws: 1 for all sizes alike, more for
## fewer large ones.
@export_range(1, 4) var smallest_of: int = 1
## Between two of them, or one of them and anything else solid, there are at
## least so many metres. Only for what is solid.
@export var apart: float = 1.5

@export_group("Where")
## Ground steeper than this has none, degrees.
@export_range(0.0, 90.0) var steepest: float = 30.0
## Share of them left on a worn way.
@export_range(0.0, 1.0) var on_way: float = 0.0
## How much further from a worn way than its edge the middle of one stays, m:
## for what is so wide that it would hang into the ruts.
@export var off_way: float = 0.0
## Share of them left on the level floor round the yard. More than 1 for what
## makes up there for the hollows and banks it has none of.
@export_range(0.0, 3.0) var on_pad: float = 0.0
## Share of those left within its boundary, where people have trodden.
@export_range(0.0, 1.0) var in_yard: float = 1.0
## Share of them a browser draws. Only for what is never solid.
@export_range(0.0, 1.0) var in_browser: float = 1.0
