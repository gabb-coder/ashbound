class_name SoundLayer
extends Resource
## One part of a sound: several recordings of the same thing, one of which
## is played each time, a little higher or lower and louder or quieter than
## the last.

## The recordings. Fewer than SoundSet.MIN_VARIATIONS is reported.
@export var streams: Array[AudioStream] = []
## Level of this part against the others in its set, dB.
@export var volume_db: float = 0.0
## Each play is louder or quieter by up to this much, dB.
@export var volume_variation_db: float = 1.5
## How much higher (or lower, negative) than recorded it plays, semitones.
@export var pitch_semitones: float = 0.0
## Each play is higher or lower by up to this much, semitones.
@export var pitch_variation_semitones: float = 1.0
## This part stays out below this loudness (0 to 1): gear only rattles at a
## run.
@export_range(0.0, 1.0) var min_loudness: float = 0.0
## Plays of this part that may sound at once; the oldest gives way. 0 for no
## limit. Keeps the long tail of a shot from piling up in automatic fire.
@export var max_voices: int = 0

@export_group("Carry")
## Distance at which it is as loud as recorded, m. Farther is quieter.
@export var full_volume_distance: float = 3.0
## Distance beyond which it is not heard at all, m. 0 for no limit.
@export var max_distance: float = 60.0
