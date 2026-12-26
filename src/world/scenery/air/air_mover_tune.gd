class_name AirMoverTune
extends Resource
## How one sort of thing moves in the wind, and what it sounds like.

@export_group("Swing")
## How far it swings to either side in the hardest gust, degrees, and how
## long there and back takes, s: what hangs `l` m deep needs 2 * sqrt(l).
@export var degrees: float = 1.0
@export var period: float = 4.8
## How far the wind holds it over while it blows, degrees.
@export var lean_degrees: float = 0.5
## The same about the upright.
@export var twist_degrees: float = 0.0
@export var twist_period: float = 9.0
## It follows the wind of the last so many seconds: heavy things late.
@export var follows_for: float = 5.0
## Below this strength of the wind (0 to 1) it lies still.
@export_range(0.0, 1.0) var lifts_from: float = 0.0

@export_group("Turning")
## Turns for each second of the hardest wind.
@export var turns_a_second: float = 0.16
## How much slower it goes past the bent place, a share of its speed.
@export_range(0.0, 0.95) var hitch: float = 0.8

@export_group("Cloth")
## How many waves lie on a metre of it. A long cloth has long ones, and its
## rows of points lie too far apart for short ones.
@export var waves: float = 0.9

@export_group("Look")
## The one of its materials (SceneryMaterials) that casts its shadow.
@export var casts: StringName = &""

@export_group("Sound")
@export var sound: SoundSet
## It is quiet below this strength of the wind, 0 to 1.
@export_range(0.0, 1.0) var sounds_from: float = 0.4
## At least so long between two sounds of the same thing, s.
@export var least_gap: float = 7.0
