class_name ReverbSettings
extends Resource
## The reverberation of one kind of place, as the mixer's reverb takes it.

## How large the space sounds, 0 to 1.
@export_range(0.0, 1.0) var room_size: float = 0.5
## How quickly its surfaces soak up high frequencies, 0 to 1.
@export_range(0.0, 1.0) var damping: float = 0.5
## How much reverberation is added to the sound itself, 0 to 1.
@export_range(0.0, 1.0) var wet: float = 0.1
## How wide the reverberation is spread between the ears, 0 to 1.
@export_range(0.0, 1.0) var spread: float = 1.0
## Time before the first reflection comes back, ms.
@export var predelay_ms: float = 20.0
