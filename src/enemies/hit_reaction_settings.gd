class_name HitReactionSettings
extends Resource
## How a target's figure rocks when it is hit. Angles are degrees, times
## seconds. A light hit is a flinch; a heavy one is a stagger, which is
## bigger and slower to recover from.

## Speed the figure is knocked away at per point of damage, degrees per
## second.
@export var push_per_damage: float = 5.0
## How much harder a hit to each zone knocks the figure, by zone name. Zones
## not listed count as 1.
@export var zone_scale: Dictionary[StringName, float] = {&"head": 1.5}
## The figure is never knocked faster than this, degrees per second.
@export var max_push: float = 400.0
## How fast a flinch settles, radians per second (spring stiffness).
@export var frequency: float = 13.0

@export_group("Stagger")
## A hit doing at least this much damage staggers.
@export var stagger_damage: float = 35.0
## How fast a stagger settles, radians per second. Slower than a flinch, so
## the same knock also carries the figure further.
@export var stagger_frequency: float = 8.0

@export_group("Impact hold")
## Tilt taken at the instant of the hit, as the travel this many seconds of
## the knock would cover, s.
@export var jolt_seconds: float = 0.012
## How long the figure holds that first jolt before it swings, s. Cosmetic:
## nothing but the figure waits.
@export var hold_seconds: float = 0.03
## The same hold for a staggering hit, s.
@export var stagger_hold_seconds: float = 0.07
