class_name ChapterPlaces
extends Resource
## Where a chapter happens: where its crew starts and wakes, and every place
## it speaks of that is not in the yard. All canonical, m, heights and all.
## They are fitted to the story's one valley: tests/test_story_places.gd holds
## each to the ground.

@export_group("The crew")
## Where the players start, as StoryWakePlace.spots, and which way they face,
## yaw in radians.
@export var start: PackedVector3Array = PackedVector3Array()
@export var start_facing: float = 0.0
## In the order the crew comes to them: the last one that counts is used.
@export var wakes: Array[StoryWakePlace] = []

@export_group("Places")
## By the name the story knows each by (its `place_id`).
@export var at: Dictionary[StringName, Vector3] = {}
## The Standing Men who lead the way, in the order the crew meets them.
@export var men: Array[StringName] = []
