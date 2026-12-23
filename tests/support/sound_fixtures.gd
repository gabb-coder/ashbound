class_name SoundFixtures
extends RefCounted
## Sounds for tests: short silent recordings, so nothing depends on the
## game's own sound files.

## How far a test sound is heard, m.
const CARRY: float = 200.0


## `seconds` of silence.
static func recording(seconds: float = 0.5) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 8000
	var data: PackedByteArray = PackedByteArray()
	data.resize(int(seconds * stream.mix_rate) * 2)
	stream.data = data
	return stream


## A layer of `count` recordings that plays exactly as recorded and carries
## CARRY m.
static func layer(count: int = 3, seconds: float = 0.5) -> SoundLayer:
	var made: SoundLayer = SoundLayer.new()
	for index: int in count:
		made.streams.append(recording(seconds))
	made.volume_variation_db = 0.0
	made.pitch_variation_semitones = 0.0
	made.max_distance = CARRY
	return made


## A set of one layer.
static func sound(id: StringName = &"test", count: int = 3, seconds: float = 0.5) -> SoundSet:
	var made: SoundSet = SoundSet.new()
	made.id = id
	made.layers = [layer(count, seconds)]
	return made


## A wall across the X axis at `z`, on the World layer.
static func wall(z: float, size: Vector3 = Vector3(20.0, 20.0, 0.5)) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.collision_layer = PhysicsLayers.WORLD
	body.position = Vector3(0.0, 0.0, z)
	return body
