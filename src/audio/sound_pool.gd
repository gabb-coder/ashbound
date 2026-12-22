class_name SoundPool
extends Node3D
## The voices every sound is played on. A sound made out in the world comes
## from where it was made: it arrives later the farther off it is, and
## quieter and duller when the world is in the way. A sound made by the
## listener's own body or weapon plays inside their head.
##
## When every voice is busy the one that has played longest gives way.

const BUS_WORLD: StringName = &"Sfx"
const BUS_MUFFLED: StringName = &"Muffled"
const BUS_BODY: StringName = &"Body"

## Voices for sounds out in the world.
@export var world_voices: int = 48
## Voices for the listener's own body and weapon.
@export var body_voices: int = 16
@export var propagation: SoundPropagation
## How quickly a sound that is cut short falls away, dB a second: gone in
## about a tenth of a second, too soft to pass for a sound that ends sharply.
@export var cut_fade_rate: float = 400.0
## A voice this quiet is silent, dB.
@export var silent_db: float = -60.0

var _world: Array[Node] = []
var _body: Array[Node] = []
## What each voice last played, and when: higher started later.
var _layer_of: Dictionary[Node, SoundLayer] = {}
var _started: Dictionary[Node, int] = {}
var _starts: int = 0
## Where the sound each world voice plays was made, canonical.
var _made_at: Dictionary[Node, Vector3] = {}
## World voices cut short, falling away.
var _fading: Array[AudioStreamPlayer3D] = []
var _picker: SoundPicker = SoundPicker.new()
## Sounds made but not yet arrived at the listener.
var _on_the_way: Array[Arrival] = []


func _ready() -> void:
	for index: int in world_voices:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		add_child(voice)
		_world.append(voice)
	for index: int in body_voices:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = BUS_BODY
		add_child(voice)
		_body.append(voice)
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)


func _process(delta: float) -> void:
	_fade(delta)
	for index: int in range(_on_the_way.size() - 1, -1, -1):
		var arrival: Arrival = _on_the_way[index]
		arrival.seconds_left -= delta
		if arrival.seconds_left <= 0.0:
			_on_the_way.remove_at(index)
			_sound_at(arrival.sound, arrival.world_position, arrival.loudness)


## Plays `sound` inside the listener's head.
func play_in_head(sound: SoundSet, loudness: float) -> void:
	var set_db: float = sound.level_db(loudness)
	for layer: SoundLayer in sound.layers:
		var voice: AudioStreamPlayer = _voice_for(_body, layer, loudness) as AudioStreamPlayer
		if voice != null:
			voice.volume_db = _picker.volume_db(layer, set_db)
			voice.play()


## Plays `sound` from `world_position` (canonical), once it has had time to
## reach the listener. One made too far off for any of it to be heard is
## dropped here, before it costs a ray or takes a voice from another.
func play_at(sound: SoundSet, world_position: Vector3, loudness: float) -> void:
	var listener: Camera3D = get_viewport().get_camera_3d()
	var position_now: Vector3 = WorldOrigin.to_local(world_position)
	var delay: float = 0.0
	if listener != null:
		var distance: float = listener.global_position.distance_to(position_now)
		if distance > sound.carry_distance():
			return
		delay = propagation.delay_for(distance)
	if delay <= 0.0:
		_sound_at(sound, world_position, loudness)
		return
	var arrival: Arrival = Arrival.new()
	arrival.sound = sound
	arrival.world_position = world_position
	arrival.loudness = loudness
	arrival.seconds_left = delay
	_on_the_way.append(arrival)


## Breaks off `sound` made at `world_position` (canonical), whether it is
## playing or still on its way.
func cut(sound: SoundSet, world_position: Vector3) -> void:
	_on_the_way = _on_the_way.filter(func(arrival: Arrival) -> bool:
		return arrival.sound != sound or arrival.world_position != world_position)
	for voice: AudioStreamPlayer3D in _playing(_world):
		var same: bool = sound.layers.has(_layer_of.get(voice))
		if same and _made_at.get(voice) == world_position and not _fading.has(voice):
			_fading.append(voice)


## Voices sounding now, in the world and in the head.
func get_playing_count() -> int:
	return _playing(_world).size() + _playing(_body).size()


## Voices now sounding a part of `sound`.
func get_playing_count_of(sound: SoundSet) -> int:
	var count: int = 0
	for voice: Node in _playing(_world) + _playing(_body):
		if sound.layers.has(_layer_of.get(voice)):
			count += 1
	return count


## Sounds made but not yet arrived.
func get_on_the_way_count() -> int:
	return _on_the_way.size()


## The voices now sounding out in the world, for tests.
func get_world_voices_playing() -> Array[Node]:
	return _playing(_world)


## Lets every voice cut short fall away, and stops it once it is silent.
func _fade(delta: float) -> void:
	for index: int in range(_fading.size() - 1, -1, -1):
		var voice: AudioStreamPlayer3D = _fading[index]
		voice.volume_db -= cut_fade_rate * delta
		if voice.volume_db <= silent_db:
			voice.stop()
		if not voice.playing:
			_fading.remove_at(index)


func _sound_at(sound: SoundSet, world_position: Vector3, loudness: float) -> void:
	var local_position: Vector3 = WorldOrigin.to_local(world_position)
	var listener: Camera3D = get_viewport().get_camera_3d()
	var blocked: float = 0.0
	if listener != null:
		var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
		blocked = Occlusion.measure(space, local_position, listener.global_position, propagation)
	var set_db: float = sound.level_db(loudness) + propagation.level_db(blocked)
	for layer: SoundLayer in sound.layers:
		var voice: AudioStreamPlayer3D = _voice_for(_world, layer, loudness) as AudioStreamPlayer3D
		if voice == null:
			continue
		voice.volume_db = _picker.volume_db(layer, set_db)
		voice.unit_size = layer.full_volume_distance
		voice.max_distance = layer.max_distance
		voice.bus = BUS_MUFFLED if propagation.is_muffled(blocked) else BUS_WORLD
		voice.global_position = local_position
		_made_at[voice] = world_position
		_fading.erase(voice)
		voice.play()


## A voice from `voices` loaded with a recording of `layer`, or null when
## the layer stays out at this loudness or has nothing to play.
func _voice_for(voices: Array[Node], layer: SoundLayer, loudness: float) -> Node:
	if layer == null or loudness < layer.min_loudness:
		return null
	var index: int = _picker.pick(layer)
	if index < 0 or layer.streams[index] == null:
		return null
	var voice: Node = _free_voice(voices, layer)
	voice.set(&"stream", layer.streams[index])
	voice.set(&"pitch_scale", _picker.pitch_scale(layer))
	_layer_of[voice] = layer
	_starts += 1
	_started[voice] = _starts
	return voice


## An idle voice, or the one to cut short: the oldest playing `layer` when
## that layer is at its limit, otherwise the oldest of all.
func _free_voice(voices: Array[Node], layer: SoundLayer) -> Node:
	var idle: Node = null
	var oldest: Node = null
	var same: Array[Node] = []
	for voice: Node in voices:
		if not voice.get(&"playing"):
			idle = voice if idle == null else idle
			continue
		if oldest == null or _started[voice] < _started[oldest]:
			oldest = voice
		if _layer_of.get(voice) == layer:
			same.append(voice)
	if layer.max_voices > 0 and same.size() >= layer.max_voices:
		same.sort_custom(func(a: Node, b: Node) -> bool: return _started[a] < _started[b])
		return same[0]
	return idle if idle != null else oldest


func _playing(voices: Array[Node]) -> Array[Node]:
	return voices.filter(func(voice: Node) -> bool: return voice.get(&"playing"))


func _on_world_origin_shifted(shift: Vector3) -> void:
	for voice: Node3D in _world:
		voice.global_position -= shift


## A sound on its way to the listener.
class Arrival:
	extends RefCounted
	var sound: SoundSet
	## Canonical.
	var world_position: Vector3
	var loudness: float
	var seconds_left: float
