class_name ListenerReverb
extends Node
## Gives every world sound the reverberation of the place the listener is
## standing in: the mixer's reverb eases towards that of the zone around the
## camera, or of the open air outside any zone.

## The mixer bus whose reverb is driven.
@export var bus: StringName = &"Sfx"
## Out in the open.
@export var open_air: ReverbSettings
## How quickly the reverb takes on a new place, 1/s.
@export var change_rate: float = 3.0

var _effect: AudioEffectReverb
var _zone: ReverbZone


func _ready() -> void:
	var index: int = AudioServer.get_bus_index(bus)
	for slot: int in (AudioServer.get_bus_effect_count(index) if index >= 0 else 0):
		_effect = AudioServer.get_bus_effect(index, slot) as AudioEffectReverb
		if _effect != null:
			break
	if _effect == null:
		push_warning("No reverb on the %s bus: every place sounds the same" % bus)
		set_process(false)
		return
	_apply(open_air, 1.0)


func _process(delta: float) -> void:
	var listener: Camera3D = get_viewport().get_camera_3d()
	_zone = ReverbZone.find_at(get_tree(), listener.global_position) if listener != null else null
	var place: ReverbSettings = _zone.reverb if _zone != null and _zone.reverb != null else open_air
	_apply(place, 1.0 - exp(-change_rate * delta))


## The zone the listener was in on the last frame; null in the open.
func get_zone() -> ReverbZone:
	return _zone


## How much reverberation the mixer is adding now, 0 to 1.
func get_wet() -> float:
	return _effect.wet if _effect != null else 0.0


func _apply(place: ReverbSettings, share: float) -> void:
	_effect.room_size = lerpf(_effect.room_size, place.room_size, share)
	_effect.damping = lerpf(_effect.damping, place.damping, share)
	_effect.wet = lerpf(_effect.wet, place.wet, share)
	_effect.spread = lerpf(_effect.spread, place.spread, share)
	_effect.predelay_msec = lerpf(_effect.predelay_msec, place.predelay_ms, share)
