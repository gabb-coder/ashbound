class_name Sounds
extends RefCounted
## The one way to make a sound in the world. It raises EventBus.noise_made,
## which the audio director plays and enemies hear.

## Places already reported for having no sound to make.
static var _reported: Dictionary[String, bool] = {}


## Makes `sound` at `world_position` (canonical). `loudness` is 0 to 1.
## `maker_peer_id` is the player whose body or weapon made it, 0 for
## anything else. A missing sound is reported once, naming `what` should
## have made it; it is never replaced by a stand-in.
static func make(
	sound: SoundSet,
	world_position: Vector3,
	loudness: float = 1.0,
	maker_peer_id: int = 0,
	what: String = "",
) -> void:
	if sound == null:
		if not _reported.has(what):
			_reported[what] = true
			push_warning("No sound for %s: it is silent" % what)
		return
	if loudness <= 0.0:
		return
	EventBus.noise_made.emit(sound, world_position, minf(loudness, 1.0), maker_peer_id)


## Breaks off `sound`, made earlier at exactly `world_position` (canonical),
## if it is still to be heard: whatever made it stopped.
static func cut(sound: SoundSet, world_position: Vector3) -> void:
	if sound != null:
		EventBus.noise_cut.emit(sound, world_position)
