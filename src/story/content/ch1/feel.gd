class_name StoryFeel
extends Resource
## Every number that decides how the story's things in the yard look, sound
## and move: vents, lids and Standing Men. (How packs arrive is
## PackCueSettings; how animals give up, their archetype.)
##
## Shares are of what the yard has in free roam: 1 is a vent burning there.

@export_group("Holds")
## Lifting a lid off the sledge or the ground, s.
@export var take_seconds: float = 1.0
## Setting a carried lid on a vent, s.
@export var set_seconds: float = 1.5
## Packing the edge of one alone, s; two at it take half that.
@export var pack_seconds: float = 12.0
@export var most_packers: int = 2
## Taking ammunition from the sledge, s.
@export var ammo_seconds: float = 2.0
## How far a lid is laid beside its vent, m from the middle: where it is
## found when it has to come off again.
@export var lid_beside: float = 2.2

@export_group("Lid opening")
## A set lid drops this far onto the vent, m, falling freely.
@export var lid_drop: float = 0.45
## When its first half starts over, s after it was set, and how long it
## takes. It goes slowly up, and slams down by its own weight.
@export var first_fold_at: float = 0.45
@export var first_fold_seconds: float = 0.6
## The same for the second.
@export var second_fold_at: float = 1.15
@export var second_fold_seconds: float = 0.55
## How the two slams ring against the drop, 0 to 1.
@export var fold_loudness: float = 0.5
## How loud a lid laid down on open ground is, 0 to 1.
@export var lay_down_loudness: float = 0.25

@export_group("Open vent")
## The vent whose turn it is smokes this much taller and wider than the
## others, so that it is told from them across the yard.
@export var wanted_plume: float = 1.8

@export_group("Vent under a lid")
## The glow of the ground round a lid that is set but not packed, and how
## much further out it reaches: the fire is pressed out at the sides.
@export var set_heat: float = 1.3
@export var set_reach: float = 1.7
## The light that still gets out.
@export var set_light: float = 0.45
## The same as the last of the edge is packed.
@export var packed_heat: float = 0.45
@export var packed_reach: float = 1.35
@export var packed_light: float = 0.1
## Smoke and sparks that still get out of an unpacked lid.
@export var set_smoke: float = 0.7
@export var set_sparks: float = 0.5
## How quickly a vent follows a lid that is set or taken off, 1/s.
@export var follow_rate: float = 3.0
## A sealed vent dies over this long, s.
@export var die_seconds: float = 2.0

@export_group("Vent Five's flare")
## Sealed, it first glows this much brighter than an open vent.
@export var flare_peak: float = 2.0
## Up to that, at it, and down to nothing, s.
@export var flare_up_seconds: float = 1.5
@export var flare_hold_seconds: float = 1.0
@export var flare_down_seconds: float = 3.0
## How far out the ground glows then.
@export var flare_reach: float = 1.9

@export_group("Vent fire sound")
## Level of the fire in an open vent, dB, and what a lid takes off it.
@export var fire_level_db: float = -14.0
@export var fire_set_db: float = -6.0
@export var fire_packed_db: float = -16.0
## Under a lid it sounds this much lower, semitones.
@export var fire_set_semitones: float = -3.0
## It is out below this, dB.
@export var fire_silent_db: float = -50.0

@export_group("Hum")
## The Standing Men's hum in the story: heard this far, m, as loud as its
## level up to this close, m, at this level, dB. Free roam keeps its own.
@export var hum_reach: float = 130.0
@export var hum_full_distance: float = 5.0
@export var hum_level_db: float = -20.0
## Each vent that is sealed lowers it by this, semitones, and the end of the
## chapter once more.
@export var hum_step_semitones: float = -1.0

@export_group("Standing Men")
## One that is down gets up again after a time between these, s, that the
## host chooses.
@export var rise_after_least: float = 2.0
@export var rise_after_most: float = 6.0
## How it goes over: the speed its top is sent off at, degrees/s, and what
## gravity adds, 1/s2 (3 g / 2 h for something 1.8 m high).
@export var fall_push: float = 35.0
@export var fall_gravity: float = 8.2
## Distance from its middle to the edge of its foot, which it falls over, m.
@export var foot_radius: float = 0.44
## How far over it lies, degrees: on its chest or back, where its collar
## meets the ground, and on its side, where a shoulder does.
@export var lying_degrees: float = 96.0
@export var lying_on_side_degrees: float = 92.0
## The share of its speed it bounces with.
@export var bounce: float = 0.22
## How long it takes to be hauled up again, s.
@export var haul_up_seconds: float = 1.1

@export_group("Peg's falls")
## On her cue she falls this often, the last time for good.
@export var peg_falls: int = 3
## How long she lies between, s, and stands between, s.
@export var peg_down_seconds: float = 1.5
@export var peg_up_seconds: float = 2.0

@export_group("Once only")
## How long after its moment something that happens once is still worth
## hearing, s: a player who joins later is not told of it as new.
@export var fresh_seconds: float = 2.0

@export_group("Lid left behind")
## One that lies further than this from the sledge and every vent, m, and has
## had nobody within the second for the third, s, is beside the sledge again.
@export var stray_distance: float = 60.0
@export var stray_company: float = 40.0
@export var stray_seconds: float = 15.0


## How long a lid takes to be all the way open, s.
func lid_open_seconds() -> float:
	return second_fold_at + second_fold_seconds


func flare_seconds() -> float:
	return flare_up_seconds + flare_hold_seconds + flare_down_seconds
