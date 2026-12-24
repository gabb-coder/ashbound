class_name StoryDirectorSettings
extends Resource
## How a chapter is played out in the yard: what its cues set off there, and
## when a player counts as looking at something. One to a chapter, as
## `content/<chapter>/direction.tres`.

@export var chapter: ChapterData

@export_group("Cues")
## The animals each cue calls.
@export var packs: Array[StoryDirectorPack] = []

@export_group("Animals of a place")
## The places whose own animals stand there during this chapter
## (StoryStandingPack), by the `site` of their StoryPacks.
@export var standing_at: Array[StringName] = []

@export_group("Standing Men")
## Where each stands, canonical m, by the name his falls are counted under
## (`knocked.<name>`).
@export var men: Dictionary[StringName, Vector3] = {}
## A target shot down this near to where he stands is him, m.
@export var man_radius: float = 1.5

@export_group("Looking")
## A place is in view within this angle of where a player looks, degrees:
## well inside the edges of the screen.
@export_range(0.0, 90.0, 0.1, "degrees") var view_half_angle: float = 35.0
## And no further from them than this, m.
@export var view_distance: float = 60.0
## What has to be seen of a place is this far above it, m.
@export var view_height: float = 1.2
## How often it is looked, s.
@export var look_seconds: float = 0.2
