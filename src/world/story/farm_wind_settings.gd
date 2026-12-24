class_name FarmWindSettings
extends Resource
## How the wind over the farm sounds once it gets up (FarmWind). Its gusts
## are the barn roof's (RoofBang), so the roof bangs because the wind blows.

@export_group("Coming and going")
## It takes this long to get up, s.
@export var rises_for: float = 4.0
## A gust is heard this long before the first bang it causes...
@export var gust_comes_before: float = 1.4
## ...and dies away this long after the last, s.
@export var gust_dies_for: float = 2.6
## How much of a gust is left in a lull, 0 to 1.
@export_range(0.0, 1.0) var lull_strength: float = 0.45
## How often it is asked how hard the wind blows, s. The loops ease between.
@export var look_seconds: float = 0.1
## How long it takes to die down when the story moves on, s.
@export var ends_for: float = 2.0
## A gust that should have been heard this long ago still is, s.
@export var fresh_seconds: float = 0.5

@export_group("The loops")
## Level of each at strength 0 and 1, dB.
@export var quietest_db: float = -34.0
@export var loudest_db: float = -14.0
## How much lower and higher than recorded it blows then, semitones.
@export var lowest_semitones: float = -2.0
@export var highest_semitones: float = 1.5
