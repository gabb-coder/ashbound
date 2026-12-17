class_name SoundPicker
extends RefCounted
## Chooses which recording of a layer plays next, and how it is varied.
## Every recording is used once before any comes round again, and the same
## one never plays twice running.
##
## Holds no reference to the scene.

const SEMITONES_PER_OCTAVE: float = 12.0

var _rng: RandomNumberGenerator
## Recordings still to play this time round, by layer.
var _left: Dictionary[SoundLayer, PackedInt32Array] = {}
## The recording played last, by layer.
var _last: Dictionary[SoundLayer, int] = {}


func _init(rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	_rng = rng


## Index of the recording of `layer` to play now; -1 when it has none.
func pick(layer: SoundLayer) -> int:
	var count: int = layer.streams.size()
	if count == 0:
		return -1
	var left: PackedInt32Array = _left.get(layer, PackedInt32Array())
	if left.is_empty():
		left = PackedInt32Array(range(count))
	var slot: int = _rng.randi_range(0, left.size() - 1)
	if count > 1 and left[slot] == _last.get(layer, -1):
		slot = (slot + 1) % left.size()
	var chosen: int = left[slot]
	left.remove_at(slot)
	_left[layer] = left
	_last[layer] = chosen
	return chosen


## Playback speed for this play of `layer`: 1 is as recorded.
func pitch_scale(layer: SoundLayer) -> float:
	var varied: float = _rng.randf_range(-1.0, 1.0) * layer.pitch_variation_semitones
	return pow(2.0, (layer.pitch_semitones + varied) / SEMITONES_PER_OCTAVE)


## Level for this play of `layer` in a set played at `set_db`, dB.
func volume_db(layer: SoundLayer, set_db: float) -> float:
	return set_db + layer.volume_db + _rng.randf_range(-1.0, 1.0) * layer.volume_variation_db
