class_name StoryDirectorPack
extends Resource
## Animals that come when a cue of the story fires (StoryPacks.call_pack).

## The StoryCue that calls them.
@export var cue: StringName = &""
## Where they live: the StoryPacks with this `site`. Empty for the yard's.
@export var site: StringName = &""
## The den of that site's they come from; -1: as the FetcherRoster has it.
@export var den: int = -1
## The place they heard something at.
@export var place: StringName = &""
## Which of the FetcherRoster's animals, all of one den.
@export var numbers: PackedInt32Array = PackedInt32Array()
## The share of its health each comes with, 0 to 1.
@export_range(0.0, 1.0) var health_share: float = 1.0
## How long after the cue they come, s.
@export var delay: float = 0.0
