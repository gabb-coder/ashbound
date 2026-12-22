class_name BrainSettings
extends Resource
## How a monster's brain carries out what its archetype and perception ask:
## the head's turn, the push off packmates, when it counts a point reached,
## how it places itself round its quarry and when it may attack. Distances
## are metres, times seconds, angles degrees.

## A point it was sent to look into counts as reached this close, m.
@export var reach_point_distance: float = 2.0
## How fast the head turns towards what it looks at, per second: each tick it
## goes 1 − exp(−rate × Δt) of the way there.
@export var head_turn_rate: float = 6.0
## How long the head keeps to the bearing a hit came from, s.
@export var hit_look_seconds: float = 1.0
## The velocity a packmate's push adds per m/s² of push: how long the push is
## taken to act for, s.
@export var separation_seconds: float = 0.5
## Below this wished speed it faces what it looks at instead of where it goes,
## m/s.
@export var face_travel_speed: float = 0.3
## A slot the quarry cannot see is pulled in this far short of what blocks
## the view, m.
@export var slot_cover_margin: float = 0.5
## How many places it tries for each search point before it gives that one
## up.
@export var search_point_tries: int = 8
## It attacks only a quarry this close to straight ahead, degrees.
@export var attack_front_angle: float = 30.0
## A quarry that has stood this long where it cannot be got at (off the ground
## the pack walks, or past its leash) is given up, s.
@export var out_of_reach_seconds: float = 3.0
## How often it decides afresh whom to heed and how to move, Hz, on ticks
## spread by its id; also on any tick a sound or hit comes in and on a
## state's first tick. In between it keeps to what it last decided, its
## state still timed, its head still turned and its body still driven, every
## tick. As often as its sight looks (PerceptionSettings.sight_rate_hz):
## between looks only a sound or a hit tells it anything new.
@export var decide_hz: float = 10.0
## How often a hunter works out its slot and where to go afresh, Hz, on
## ticks spread by its id.
@export var hunt_refresh_hz: float = 5.0
## How often a hunter without an attack token asks its pack for one, Hz, on
## ticks shared by every hunter, so the pack weighs them together. Holding
## one, it also asks each time it decides.
@export var token_ask_hz: float = 5.0
