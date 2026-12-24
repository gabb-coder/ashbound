class_name DigSettings
extends Resource
## How a kind of monster digs at a wall that rang (MonsterStateId.Id.DIG):
## where it stands, how long it keeps at it, and how it moves. It is no
## attack: nothing it does here hurts anyone, and it has no telegraph.
## Metres, seconds, degrees. The defaults are the blind fetcher's.

@export_group("Place")
## Where along the wall one digs: its root this far out from it, m, and each
## this far from the next, m.
@export var stand_off: float = 1.3
@export var spacing: float = 1.9
## This near to what rang it picks its place, m.
@export var pick_within: float = 8.0
## It looks for a wall this far round the ground beside what rang, m, this
## high above it, m, and counts as one what leans no further than this from
## upright, degrees.
@export var wall_reach: float = 4.0
@export var probe_height: float = 0.5
@export var most_lean: float = 25.0
## What rang more than this high up rang overhead: it then looks for its wall
## up to this far from there towards itself, m.
@export var overhead: float = 3.0
@export var overhead_aside: float = 6.0
## It tries this many places to each side of the nearest one.
@export var places_a_side: int = 4
## Where the wall is full it goes on round the corner, from this far behind
## the first one's face, m.
@export var corner_depth: float = 1.0
## It cannot get by nearer than this to another at work, m.
@export var shoulder_room: float = 1.1
## It passes behind one at work this far from where that one stands, m.
@export var pass_behind: float = 2.4
## Another at work takes up this share of `spacing` to either side of it.
@export_range(0.0, 1.0) var taken_share: float = 0.9
## Two bits of wall whose faces turn no more than this from each other are the
## same wall: the cosine of the angle between them.
@export_range(0.0, 1.0) var same_facing: float = 0.95
## A place this far off ground it can walk is none, m.
@export var ground_slack: float = 0.35
## It digs no further than this from its place, along the wall, m.
@export var place_slack: float = 0.2

@export_group("Time")
## It goes on for this long after what drew it was last heard, s; and for as
## long as this has it after a sound whose set is named here (SoundSet.id).
@export var dig_seconds: float = 25.0
@export var linger: Dictionary[StringName, float] = {}
## Another ring within this far of where it digs is the same wall, m.
@export var same_wall: float = 9.0
## It gives up on a place it has not got to in this long, s.
@export var going_seconds: float = 20.0
## It looks for another once it has got no further than this, m, in so long, s.
@export var held_up_within: float = 0.4
@export var held_up_seconds: float = 2.0
## It runs to this far short of its place, m, then steps up to it and squares
## up to the wall at this pace, m/s, taking at most this long over each, s.
@export var run_up: float = 0.7
@export var settle_speed: float = 1.2
@export var settle_seconds: float = 1.5
## Stepping up, it slows as it gets near: sideways along the wall by so much
## for each metre left, and straight at it by so much, (m/s)/m = 1/s.
@export var aside_ease: float = 3.0
@export var closing_ease: float = 4.0
## It steps straight at the wall once it is turned this near square to it, and
## digs once it is this near its distance and turned this near, m and rad.
@export var closing_turn: float = 0.5
@export var square_within: float = 0.05
@export var square_turn: float = 0.1

@export_group("Listening")
## When it stops it lifts its head and stands listening for this long, s, and
## hears so many times as far as at any other time, ×.
@export var listen_seconds: float = 4.0
@export var listen_hearing: float = 1.5
## How far it lifts its head for it, m; how far it turns it to either side,
## degrees, and how long it takes from one side to the other and back, s.
@export var listen_head_rise: float = 0.1
@export var listen_sweep: float = 42.0
@export var listen_sweep_seconds: float = 2.6

@export_group("Strokes")
## Quick, and careful: this many strokes of the forepaws in turn, each this
## long, s, then a pause this long, head up, to listen, s.
@export var burst_strokes: int = 9
@export var stroke_seconds: float = 0.3
@export var pause_seconds: float = 1.5
## How long it takes to put its head down to it, and to lift it, s.
@export var ease_seconds: float = 0.3
## How high up the wall a paw goes, and how far ahead of where it stands, m.
@export var paw_lift: float = 0.42
@export var paw_reach: float = 0.62

@export_group("Body")
## How far its shoulders and head go down to it, how far it draws its head
## back out of the way of its paws, m, and what share of that is left as it
## listens.
@export var chest_drop: float = 0.14
@export var head_drop: float = 0.34
@export var head_back: float = 0.12
@export_range(0.0, 1.0) var listening_share: float = 0.25
## How far its nose points down, degrees.
@export var head_pitch: float = -48.0
## How hard it breathes, 0 to 1.
@export_range(0.0, 1.0) var effort: float = 0.55

@export_group("Sound")
## A stroke raking the wall, from where it digs.
@export var sound: SoundSet
@export_range(0.0, 1.0) var loudness: float = 0.8

@export_group("Dust")
## What a stroke throws up at the foot of the wall, an ImpactBurst; none
## without. How much of it, 0 to 1.
@export var dust: PackedScene
@export_range(0.0, 1.0) var dust_share: float = 0.7
## How far out from the wall it comes up, m.
@export var dust_out: float = 0.3
## Nobody further off than this sees it, so it is left out, m.
@export var dust_within: float = 60.0


## How long it goes on after a sound of set `sound_id`, s.
func seconds_after(sound_id: StringName) -> float:
	return linger.get(sound_id, dig_seconds)
