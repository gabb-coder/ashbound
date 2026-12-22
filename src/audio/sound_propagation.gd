class_name SoundPropagation
extends Resource
## How a sound gets from where it is made to the listener: how long it
## takes, and what the world in between does to it.

## Speed of sound, m/s. A distant sound is heard that much later; 0 plays
## everything at once.
@export var speed_of_sound: float = 343.0
## A sound that would arrive sooner than this is played at once, s.
@export var shortest_delay: float = 0.02

@export_group("Occlusion")
## Level lost when the world fully blocks the way, dB.
@export var blocked_db: float = -9.0
## Share of the way blocked (0 to 1) from which the sound is also muffled,
## losing its high frequencies.
@export_range(0.0, 1.0) var muffle_share: float = 0.5
## Sound bends round edges, so the way is also tried to points this far to
## each side of the source and above it, m. A source only just out of sight
## is only partly blocked.
@export var side_reach: float = 0.7
## Share of the result decided by the straight line; the rest is shared by
## the lines to the sides (0 to 1).
@export_range(0.0, 1.0) var direct_weight: float = 0.5
## The lines stop this far short of the source, m, so the surface a sound
## comes from does not block it.
@export var source_clearance: float = 0.2
## A sound is taken to come from this far above where it is made, m. A footfall
## is made at ground level, where the least unevenness of open ground is in the
## way, but sound bends over a rise this low. Monsters hear by the same value.
@export var source_lift: float = 0.5
## Beyond this only the straight line is tried, m. From far off the lines to
## the sides run almost along it and would cost much to say the same.
@export var straight_line_distance: float = 100.0


## Seconds a sound made `distance` metres away takes to arrive; 0 when it
## is close enough to play at once.
func delay_for(distance: float) -> float:
	if speed_of_sound <= 0.0:
		return 0.0
	var delay: float = distance / speed_of_sound
	return delay if delay >= shortest_delay else 0.0


## Level change for a sound whose way is `blocked` (0 to 1), dB.
func level_db(blocked: float) -> float:
	return blocked_db * clampf(blocked, 0.0, 1.0)


func is_muffled(blocked: float) -> bool:
	return blocked >= muffle_share
