class_name StandingPackSettings
extends Resource
## When the animals that live at a place are put there and taken away again
## (StoryStandingPack). Distances are metres across the ground, times seconds.

@export_group("There")
## Each is put at its own spot once a living player is this near it, m,
@export var come_within: float = 250.0
## and none is this near, m, or could see it from this near, m. From further
## off one is a few pixels tall, and is not seen to appear.
@export var clear_of_players: float = 60.0
@export var seen_within: float = 150.0

@export_group("Away")
## It is taken away, and only remembered, once every living player is this far
## both from it and from its spot, m, and it hunts nobody.
@export var leave_beyond: float = 350.0
## How often that is looked at, s.
@export var look_seconds: float = 0.5
