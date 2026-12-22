class_name PackCoordinatorSettings
extends Resource
## How a pack lays out the places round its quarry, beyond what the
## archetype gives (slot_angles, slot_radius, front_cross_penalty and the
## rest of its Pack group). Distances are metres.

## A member's way to a slot crosses the quarry's front when it crosses the
## line the quarry faces along no further ahead of the quarry than this, m:
## through where the quarry looks and aims. Such a way costs the archetype's
## front_cross_penalty more when slots are handed out.
@export var front_cross_radius: float = 3.0
## How many of the archetype's slot_angles, from the first, a pack uses
## while at most that many members hunt one quarry. A bigger hunt uses all
## of them (the Ashmaw's ±130° slots).
@export var base_slot_count: int = 4
