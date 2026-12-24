class_name StoryWakePlace
extends Resource
## A place of a chapter where the crew comes back to life, and where a friend
## who joins later turns up, from when the crew has got that far (StoryStarts).

## Which one it is, for whoever reads the data.
@export var id: StringName = &""
## It counts while the state's `key` is `value`. An empty key: from the
## chapter's beginning.
@export var key: StringName = &""
@export var value: StringName = &""
## Where a player's feet are put, canonical, on the ground: one for each
## place in the crew, and as many again for when somebody stands there.
@export var spots: PackedVector3Array = PackedVector3Array()
