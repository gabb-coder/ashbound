class_name AcrePlaces
extends Node3D
## Puts a StoryPlace at each of a chapter's places (ChapterPlaces.at), under
## the name the story knows it by, on every peer. Where they are is data and
## held to the land by a test; whoever builds something there puts none of
## their own. Stands at the canonical origin, as all of the story level does.

@export var places: ChapterPlaces


func _ready() -> void:
	for id: StringName in places.at:
		var place: StoryPlace = StoryPlace.new()
		place.name = String(id).replace(".", "_").to_pascal_case()
		place.place_id = id
		place.position = places.at[id]
		add_child(place)
