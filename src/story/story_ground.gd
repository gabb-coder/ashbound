class_name StoryGround
extends RefCounted
## Which ground the story is played on: always the one its levelled places
## were fitted to (SiteLayout), where free roam has a new one each time the
## game starts. A guest gets its host's, as in free roam (NetManager).

var sites: SiteLayout = preload("res://src/world/sites/story_sites.tres")

## The ground free roam had when the story took its place; 0 for none.
var _free_seed: int = 0


## `kind` of world is played from now on, on its own ground.
func suit(kind: GameState.WorldKind) -> void:
	GameState.enter_world(kind, _seed_for(kind))


func _seed_for(kind: GameState.WorldKind) -> int:
	var is_story_ground: bool = GameState.ground_seed == sites.world_seed
	if kind == GameState.WorldKind.STORY:
		if not is_story_ground:
			_free_seed = GameState.ground_seed
		return sites.world_seed
	if not is_story_ground:
		return GameState.ground_seed
	return _free_seed if _free_seed != 0 else randi_range(1, GameState.MAX_WORLD_SEED)
