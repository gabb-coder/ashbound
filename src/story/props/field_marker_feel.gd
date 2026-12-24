class_name FieldMarkerFeel
extends Resource
## Every number of the Standing Men out in the fields (FieldMarker): their
## hum, and how one is stood up by hand. How one falls is the yard's own
## (StoryFeel).

@export_group("Hum")
## Heard this far, m, as loud as its level up to this close, m, at this
## level, dB.
@export var hum_reach: float = 200.0
@export var hum_full_distance: float = 9.0
@export var hum_level_db: float = -16.0
## For one that is only to be heard from nearby, m.
@export var short_reach: float = 40.0

@export_group("Standing him up")
@export var raise_seconds: float = 2.5
@export var most_raisers: int = 2
## How quickly he follows the hands that lift him, 1/s.
@export var lift_rate: float = 9.0
## How high the hold is on him, m above the ground, and how far towards his
## head, m.
@export var hold_height: float = 0.9
@export var hold_along: float = 0.7
## Heard while he comes up: as long as one player takes (raise_seconds), and
## cut short when he is let go, or stands before that.
@export var lift_sound: SoundSet
## His foot going back into the ground once he stands.
@export var raise_sound: SoundSet

@export_group("Falling")
@export var fall: StoryFeel
@export var land_sound: SoundSet
## Let go of half way up, he comes down at least this loud, 0 to 1.
@export_range(0.0, 1.0) var least_landing: float = 0.25
## Lifted no further than this, he makes no sound as he is let go of, 0 to 1.
@export_range(0.0, 1.0) var silent_landing: float = 0.06
## How far ahead of his foot the ground is looked at, for how far over he
## lies on a slope, m.
@export var slope_reach: float = 1.5
