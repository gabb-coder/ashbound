class_name AshSettings
extends Resource
## Pale dust that gusts drive over the ground: long thin streams close to it
## and now and then a whirl. Thin on purpose: a fight has to be read through
## it.

@export var gusts: GustSettings
## Colour of the dust in white light; its brightness is a share of 1.
@export var tint: Color = Color(0.62, 0.59, 0.55)

@export_group("Streams")
## How many there are, in a browser fewer, round the eye in a square with
## sides of `box` m. They are gone `fades_to` m from the eye.
@export var count: int = 90
@export var web_count: int = 56
@export var box: float = 84.0
@export var fades_from: float = 22.0
@export var fades_to: float = 40.0
## How long and how wide the shortest and the longest are, m, and how high
## their middle runs over the ground.
@export var shortest: Vector2 = Vector2(6.0, 1.0)
@export var longest: Vector2 = Vector2(16.0, 3.4)
@export var rise: float = 0.16
## How fast they run in the hardest wind, m/s, the slow, the middling and the
## quick ones.
@export var speeds: Vector3 = Vector3(5.5, 7.0, 9.0)
## How much of what lies behind the thickest of one hides, 0 to 1.
@export_range(0.0, 1.0) var opacity: float = 0.6
## The wind that raises the first of them and that raises all, 0 to 1.
@export_range(0.0, 1.0) var from_strength: float = 0.2
@export_range(0.0, 1.0) var full_strength: float = 0.9

@export_group("Whirls")
## There may be one in every so many seconds, and this often there is, 0 to 1.
@export var whirl_every: float = 40.0
@export_range(0.0, 1.0) var whirl_share: float = 0.45
## How long it lasts, s, how high it is and how wide at its head, m.
@export var whirl_lasts: float = 9.0
@export var whirl_size: Vector2 = Vector2(1.5, 2.6)
## How far from the eye it gets up, m: never upon somebody.
@export var whirl_near: float = 12.0
@export var whirl_far: float = 30.0
## How fast it runs with the wind, m/s.
@export var whirl_speed: float = 2.2
@export_range(0.0, 1.0) var whirl_opacity: float = 0.23

@export_group("Ground")
## The ground under them is known in steps of so many m, over a square of
## `ground_side` heights; looked at anew once the eye has gone so far, m, so
## many rows in each frame.
@export var ground_step: float = 2.0
@export var ground_side: int = 52
@export var ground_slack: float = 7.0
@export var ground_rows: int = 6

@export_group("Quiet places")
## How far outside a quiet place (AirSettings) they are all there, m.
@export var quiet_edge: float = 14.0
