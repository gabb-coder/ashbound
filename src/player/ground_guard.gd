class_name GroundGuard
extends Node
## Puts this peer's own player back on the ground should it ever be under it,
## where nothing would stop its fall. The ground is streamed (ChunkManager)
## and always there before a player, so having to do this is a fault, and is
## reported as one. When the ground becomes another world's, a player it now
## covers is lifted out without a word. A child of the Player.

## A player whose feet are further under the ground than this has gone
## through it, m. Less is what a body pressed into a hollow may show.
@export var deepest: float = 2.0
## Feet are put down this far above the ground, m, so that the body clears it
## on a slope.
@export var set_down_height: float = 0.4

var _is_new_ground: bool = false

@onready var _player: Player = get_parent()


func _ready() -> void:
	set_physics_process(is_multiplayer_authority())
	EventBus.ground_seed_changed.connect(_on_world_changed)
	EventBus.world_kind_changed.connect(_on_world_changed)


func _physics_process(_delta: float) -> void:
	var ground: ChunkManager = ChunkManager.active
	if ground == null:
		return
	var at: Vector3 = _player.get_world_position()
	var under: float = ground.ground_height(at) - at.y
	if under <= (0.0 if _is_new_ground else deepest):
		_is_new_ground = false
		return
	if not _is_new_ground:
		push_warning("The player was %.1f m under the ground at %s" % [under, at])
	_is_new_ground = false
	_player.place(at + Vector3.UP * (under + set_down_height))


func _on_world_changed(_seed_or_kind: int) -> void:
	_is_new_ground = true
