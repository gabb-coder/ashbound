class_name AudioDirector
extends Node
## Plays every sound made in the world. Sounds are not played directly by
## the things that make them: they raise EventBus.noise_made, and this node
## decides how each one reaches the listener. A player hears their own body
## and weapon inside their head, and everything else from where it happened.

@onready var _pool: SoundPool = $Pool
@onready var _reverb: ListenerReverb = $Reverb


func _ready() -> void:
	EventBus.noise_made.connect(_on_noise_made)
	EventBus.noise_cut.connect(_pool.cut)


func get_pool() -> SoundPool:
	return _pool


func get_reverb() -> ListenerReverb:
	return _reverb


func _on_noise_made(
	sound: SoundSet, world_position: Vector3, loudness: float, maker_peer_id: int
) -> void:
	if maker_peer_id == NetManager.local_player_id():
		_pool.play_in_head(sound, loudness)
	else:
		_pool.play_at(sound, world_position, loudness)
