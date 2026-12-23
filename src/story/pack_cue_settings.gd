class_name PackCueSettings
extends Resource
## How the story's animals come when they are called and go when they are
## beaten (StoryPacks). Distances are metres, times seconds.

@export_group("Coming")
## They start this far from what they heard at the least, and at the most, m.
@export var nearest: float = 35.0
@export var furthest: float = 90.0
## Places are tried this far apart from each other, m.
@export var try_spacing: float = 5.0
## Ground further than this from where it was looked for is passed over, m.
@export var ground_leeway: float = 1.0
## A way counts as leading to what they heard when it ends this near it, m.
@export var way_end_leeway: float = 4.0
## They start no nearer to each other than this, m.
@export var apart: float = 2.5
## They start no nearer to any player than this, seen or not, m.
@export var clear_of_players: float = 20.0
## What of an animal must be out of sight: up to this height, and this far
## ahead of and behind its middle, m.
@export var body_height: float = 1.25
@export var body_half_length: float = 1.4

@export_group("Alone")
## With one player to face, at most this many are up and fighting at once.
@export var most_at_once_alone: int = 4

@export_group("Going")
## An animal back at its den's rest for this long counts as gone, s.
@export var calm_seconds: float = 5.0
## One that has lain down is taken away only when no player is within this,
## near enough to hear it breathe, besides none seeing it, m.
@export var leave_alone_radius: float = 18.0
## How often it is looked whether anyone sees it, s.
@export var look_seconds: float = 0.5
