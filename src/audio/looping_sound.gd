class_name LoopingSound
extends AudioStreamPlayer3D
## A sound that lasts as long as its source does: a hum, a fire, running
## water. Its recording must loop. Like every other world sound it is
## quieter and duller when the world is between it and the listener.
##
## Its level (level_db), pitch (pitch_semitones) and reach (max_distance, and
## unit_size for where it is as loud as its level) may be set at any time.

@export var propagation: SoundPropagation
## Level with nothing in the way, dB.
@export var level_db: float = -20.0
## How quickly its level follows what is in the way, 1/s.
@export var change_rate: float = 6.0
## How much higher (or lower, negative) than recorded it plays, semitones.
## Changed while it runs, it slides there.
@export var pitch_semitones: float = 0.0
## How quickly it slides there, 1/s.
@export var pitch_rate: float = 2.0

## Share of the way to the listener that is blocked, 0 to 1.
var _blocked: float = 0.0


func _ready() -> void:
	bus = SoundPool.BUS_WORLD
	volume_db = level_db


func _process(delta: float) -> void:
	if playing:
		_slide_pitch(1.0 - exp(-pitch_rate * delta))
	var listener: Camera3D = get_viewport().get_camera_3d()
	if not playing or listener == null:
		return
	if max_distance > 0.0 and global_position.distance_to(listener.global_position) > max_distance:
		# Nobody hears it from here, so what is in the way does not matter.
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_blocked = Occlusion.measure(space, global_position, listener.global_position, propagation)
	var target: float = level_db + propagation.level_db(_blocked)
	volume_db = lerpf(volume_db, target, 1.0 - exp(-change_rate * delta))
	bus = SoundPool.BUS_MUFFLED if propagation.is_muffled(_blocked) else SoundPool.BUS_WORLD


## Starts or stops the sound. It starts part-way through its recording, so
## that several of the same do not sound in step.
func set_running(running: bool) -> void:
	if running and not playing and stream != null:
		_slide_pitch(1.0)
		play(randf() * stream.get_length())
	elif not running:
		stop()


func get_blocked() -> float:
	return _blocked


## Goes `share` of the way (0 to 1) to the pitch it should have.
func _slide_pitch(share: float) -> void:
	var target: float = 2.0 ** (pitch_semitones / 12.0)
	if not is_equal_approx(pitch_scale, target):
		pitch_scale = lerpf(pitch_scale, target, share)
