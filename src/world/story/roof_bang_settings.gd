class_name RoofBangSettings
extends Resource
## When the loose sheet on the barn bangs (RoofBang), and how it moves
## (LooseSheet). Seconds on the session clock, degrees, metres.

@export_group("While the crew looks on")
## It bangs at once, and again this long after, s.
@export var calm_every: float = 90.0
## How hard, 0 to 1.
@export_range(0.0, 1.0) var calm_strength: float = 0.8
## What it sounds like then: the same tin, under a name of its own by which
## the animals tell it from a gust (PerceptionSettings.lone_ids).
@export var calm_sound: SoundSet

@export_group("In the wind")
## A gust is between so many bangs...
@export var least_bangs: int = 3
@export var most_bangs: int = 6
## ...this far apart, s.
@export var shortest_gap: float = 0.7
@export var longest_gap: float = 1.6
## The first lull after a gust, s, and what the lulls have grown to by the
## time the wind has blown for `lull_grows_for` s. They get no longer.
@export var first_lull: float = 5.0
@export var last_lull: float = 11.0
@export var lull_grows_for: float = 90.0
@export_range(0.0, 1.0) var least_strength: float = 0.7

@export_group("The sheet")
## How far the wind lifts it before the hardest bang, degrees.
@export var lift_degrees: float = 38.0
## How long it takes to lift, and then to fall, s.
@export var lift_seconds: float = 0.55
@export var slam_seconds: float = 0.13
## After the bang it quivers: how far, degrees, how often a second, and how
## quickly that dies away, 1/s.
@export var quiver_degrees: float = 2.6
@export var quiver_rate: float = 9.0
@export var quiver_dying: float = 6.0
## It lies still again after this, s.
@export var quiver_seconds: float = 1.2
## A bang this long ago is still worth hearing, s.
@export var fresh_seconds: float = 0.5
