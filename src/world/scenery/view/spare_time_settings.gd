class_name SpareTimeSettings
extends Resource
## How a machine finds out how much time its frames have to spare (SpareTime).

## Each frame has this much more than the one before, for as long as they come
## as fast as they did, ms.
@export var more: float = 0.25
## A frame is late once frames take this many times as long as usual.
@export var late: float = 1.25
## What is left of the time after a late frame, as a share.
@export_range(0.0, 1.0) var cut: float = 0.5
## How much a single frame counts in how long they are just now, as a share.
@export_range(0.0, 1.0) var counts: float = 0.25
## Frames that are at least looked at before any more is spent.
@export var looks_at: int = 6
## Where it was too much there is a ceiling from then on, this far below, ms:
## the frame that was late had been given a little more than there was.
@export var stays_below: float = 0.5
## That comes up again by so much in a frame, ms: whatever else took the time
## may be over. At 60 frames a second it is a tenth of a millisecond a second,
## and to try costs two late frames every five seconds or more.
@export var regained: float = 0.002
