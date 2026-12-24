class_name StoryGround
extends RefCounted
## Which ground the story is played on: always the one its levelled places
## were fitted to (SiteLayout), where free roam has a new one each time the
## game starts. A guest gets its host's, as in free roam (NetManager).

var sites: SiteLayout = preload("res://src/world/sites/story_sites.tres")

## The ground free roam had when the story took its place; 0 for none.
var _free_seed: int = 0


## Has `kind` of world on its own ground. Only while no world is in the tree.
func suit(kind: GameState.WorldKind) -> void:
	var is_story_ground: bool = GameState.ground_seed == sites.world_seed
	if kind == GameState.WorldKind.STORY:
		if not is_story_ground:
			_free_seed = GameState.ground_seed
			GameState.ground_seed = sites.world_seed
	elif is_story_ground:
		GameState.ground_seed = (
			_free_seed if _free_seed != 0 else randi_range(1, GameState.MAX_WORLD_SEED)
		)
