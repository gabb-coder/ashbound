extends Node
## Plays Chapter 2's sounds while the engine's movie writer records the mix,
## and prints the movie time of each. acre_sounds_capture.sh runs it and
## measures the recording: nobody has to listen, and nobody has.
##
##   --part=sets   every new set beside the ones it has to fit in with
##   --part=wind   the wind and the barn's roof, from places on the way out

const DIRECTOR_SCENE: PackedScene = preload("res://src/audio/audio_director.tscn")
const FARM_SCENE: PackedScene = preload("res://src/world/story/cold_acre.tscn")
const WIND_SCENE: PackedScene = preload("res://src/world/story/farm_wind.tscn")
const SETS: String = "res://src/audio/sets/%s.tres"
const EAR: Vector3 = Vector3(0.0, 1.6, 0.0)
const SETTLE_SECONDS: float = 0.6
const GAP_SECONDS: float = 0.5
const TAKES: int = 4
## What is played, and from how far, m: as far as a player is from it.
const PLAYED: Array[Array] = [
	["footstep_stone", 1.6], ["footstep_tile", 1.6], ["impact_stone", 12.0], ["impact_tile", 12.0],
	["impact_metal", 30.0], ["impact_tin", 30.0], ["impact_tin", 75.0], ["impact_tin_roof", 20.0],
	["impact_tin_roof", 75.0], ["rifle_fire", 1.0], ["standing_man_fall", 4.0],
	["marker_raise", 2.0], ["marker_lift", 2.0], ["lid_drag", 2.0], ["coat_cloth", 2.0],
	["note_paper", 1.5], ["dress_wound", 1.5], ["player_revive", 1.5], ["ashmaw_huff", 10.0], ["ashmaw_dig", 10.0],
	["wind_gust", 30.0],
]
## The wind is listened to from these, in the farm's frame, for so long each.
const PLACES: Dictionary[String, Vector3] = {
	"yard": Vector3(-6.0, 1.6, -4.0), "kitchen": Vector3(12.0, 1.7, -9.5),
	"note": Vector3(22.0, 1.6, 26.0), "ledge": Vector3(75.0, 6.6, -5.0),
}
const PLACE_SECONDS: float = 17.0

var _camera: Camera3D = Camera3D.new()
## When the movie began, on the real clock, s.
var _began: float = -1.0


func _ready() -> void:
	add_child(DIRECTOR_SCENE.instantiate())
	_camera.position = EAR
	add_child(_camera)
	_camera.make_current()
	await _wait(SETTLE_SECONDS)
	if OS.get_cmdline_user_args().has("--part=wind"):
		await _wind()
	else:
		await _sets()
	print("CAPTURE end %.4f" % _movie_time())
	get_tree().quit()


## The movie writer runs as fast as it can, but the wind goes by the session
## clock, which is the real one: hold the frames back to it.
func _process(_delta: float) -> void:
	if _began < 0.0:
		_began = NetManager.local_time() - _movie_time()
	var early: float = _movie_time() + _began - NetManager.local_time()
	if early > 0.0:
		OS.delay_usec(int(early * 1000000.0))


func _sets() -> void:
	for played: Array in PLAYED:
		var sound: SoundSet = load(SETS % played[0])
		var longest: float = 0.0
		for layer: SoundLayer in sound.layers:
			longest = maxf(longest, layer.streams[0].get_length())
		for take: int in TAKES:
			print("CAPTURE %s@%d %.4f" % [played[0], roundi(played[1]), _movie_time()])
			Sounds.make(sound, EAR + Vector3.FORWARD * played[1])
			await _wait(minf(longest, 3.0) + GAP_SECONDS)


func _wind() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryChapters.prepared(&"ch2")
	add_child(FARM_SCENE.instantiate())
	var wind: Node3D = WIND_SCENE.instantiate()
	add_child(wind)
	Story.state.apply({&"cue.wind": StoryCue.FIRED, &"cue.wind.at": NetManager.session_time()})
	for place: String in PLACES:
		_camera.global_position = wind.position + PLACES[place]
		print("CAPTURE %s %.4f" % [place, _movie_time()])
		await _wait(PLACE_SECONDS)


func _movie_time() -> float:
	var fps: float = ProjectSettings.get_setting("editor/movie_writer/fps", 60)
	return Engine.get_process_frames() / fps


## Waits on the physics clock, which the movie writer keeps in step.
func _wait(seconds: float) -> void:
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
