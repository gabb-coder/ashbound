extends GutTest

const DIRECTOR_SCENE: PackedScene = preload("res://src/audio/audio_director.tscn")
const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const OTHER_PEER: int = 77
## A port nothing is hosting on.
const QUIET_PORT: int = 47779

var _director: AudioDirector
var _camera: Camera3D


func before_each() -> void:
	WorldOrigin.reset()
	_director = DIRECTOR_SCENE.instantiate()
	add_child_autofree(_director)
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.make_current()


func _zone(at: Vector3, wet: float, priority: int = 0) -> ReverbZone:
	var zone: ReverbZone = ReverbZone.new()
	zone.reverb = ReverbSettings.new()
	zone.reverb.wet = wet
	zone.size = Vector3(4.0, 4.0, 4.0)
	zone.priority = priority
	add_child_autofree(zone)
	zone.global_position = at
	return zone


func test_the_mixer_has_the_buses_sounds_are_played_on() -> void:
	for bus: StringName in [SoundPool.BUS_WORLD, SoundPool.BUS_MUFFLED, SoundPool.BUS_BODY, &"Ui"]:
		assert_gt(AudioServer.get_bus_index(bus), 0, "%s bus" % bus)
	var world: int = AudioServer.get_bus_index(SoundPool.BUS_WORLD)
	var muffled: int = AudioServer.get_bus_index(SoundPool.BUS_MUFFLED)
	var body: int = AudioServer.get_bus_index(SoundPool.BUS_BODY)
	assert_true(AudioServer.get_bus_effect(world, 0) is AudioEffectReverb)
	assert_true(AudioServer.get_bus_effect(muffled, 0) is AudioEffectLowPassFilter)
	assert_eq(AudioServer.get_bus_send(muffled), SoundPool.BUS_WORLD, "muffled sounds reverberate too")
	assert_eq(AudioServer.get_bus_send(body), SoundPool.BUS_WORLD, "and so does the listener's body")
	assert_true(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "nothing clips")


func test_the_main_scene_has_an_audio_director() -> void:
	var main: Node = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	assert_true(main.get_node("AudioDirector") is AudioDirector)


func test_a_players_own_noise_is_heard_in_the_head_and_anything_else_out_in_the_world() -> void:
	var own: SoundSet = SoundFixtures.sound(&"own")
	var theirs: SoundSet = SoundFixtures.sound(&"theirs")
	var nobodys: SoundSet = SoundFixtures.sound(&"nobodys")
	var at: Vector3 = Vector3(3.0, 0.0, -2.0)
	Sounds.make(own, at, 1.0, multiplayer.get_unique_id())
	Sounds.make(theirs, at, 1.0, OTHER_PEER)
	Sounds.make(nobodys, at, 1.0)
	var pool: SoundPool = _director.get_pool()
	assert_eq(pool.get_playing_count_of(own), 1)
	assert_eq(pool.get_playing_count_of(theirs), 1)
	assert_eq(pool.get_world_voices_playing().size(), 2, "the other two are out in the world")
	for voice: AudioStreamPlayer3D in pool.get_world_voices_playing():
		assert_almost_eq(voice.global_position, at, Vector3.ONE * 0.001)


func test_a_client_still_connecting_hears_its_solo_player_as_itself() -> void:
	assert_eq(NetManager.join_game("127.0.0.1", QUIET_PORT), OK)
	var own: SoundSet = SoundFixtures.sound(&"own")
	Sounds.make(own, Vector3(3.0, 0.0, -2.0), 1.0, NetManager.HOST_PEER_ID)
	NetManager.leave_game()
	var pool: SoundPool = _director.get_pool()
	assert_eq(pool.get_playing_count_of(own), 1)
	assert_eq(pool.get_world_voices_playing().size(), 0, "in the head, not out in the world")


func test_a_sound_of_no_loudness_or_a_missing_sound_makes_no_noise() -> void:
	watch_signals(EventBus)
	Sounds.make(SoundFixtures.sound(), Vector3.ZERO, 0.0)
	Sounds.make(null, Vector3.ZERO, 1.0, 0, "a test with no sound")
	assert_signal_not_emitted(EventBus, "noise_made")
	assert_eq(_director.get_pool().get_playing_count(), 0)


func test_a_round_striking_a_surface_makes_that_surfaces_sound_where_it_struck() -> void:
	var effects: ImpactEffects = ImpactEffects.new()
	add_child_autofree(effects)
	var wall: StaticBody3D = StaticBody3D.new()
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	add_child_autofree(wall)
	var hit: HitscanResult = HitscanResult.new()
	hit.did_hit = true
	hit.collider = wall
	hit.end_position = Vector3(1.0, 2.0, -3.0)
	hit.normal = Vector3.BACK
	watch_signals(EventBus)
	effects.show_impact(hit, Vector3.FORWARD * RIFLE.muzzle_velocity * 0.5, RIFLE)
	assert_signal_emitted_with_parameters(
		EventBus, "noise_made", [STONE.impact_sound, Vector3(1.0, 2.0, -3.0), 0.5, 0]
	)
	assert_eq(_director.get_pool().get_playing_count_of(STONE.impact_sound), 1)
	for child: Node in get_tree().root.get_children():
		if child is ImpactBurst:
			child.free()


func test_the_listener_hears_the_reverb_of_the_zone_they_stand_in() -> void:
	var reverb: ListenerReverb = _director.get_reverb()
	var zone: ReverbZone = _zone(Vector3(20.0, 0.0, 0.0), 0.4)
	_camera.global_position = Vector3.ZERO
	await wait_seconds(0.2)
	assert_null(reverb.get_zone())
	assert_almost_eq(reverb.get_wet(), reverb.open_air.wet, 0.001, "open air")
	_camera.global_position = Vector3(20.5, 1.0, 0.0)
	await wait_seconds(0.15)
	assert_eq(reverb.get_zone(), zone)
	assert_between(reverb.get_wet(), reverb.open_air.wet + 0.01, 0.39, "easing in")
	await wait_seconds(2.5)
	assert_almost_eq(reverb.get_wet(), 0.4, 0.01)
	_camera.global_position = Vector3(30.0, 1.0, 0.0)
	await wait_seconds(2.5)
	assert_null(reverb.get_zone())
	assert_almost_eq(reverb.get_wet(), reverb.open_air.wet, 0.01, "and out again")


func test_where_zones_overlap_the_higher_priority_is_heard() -> void:
	var outer: ReverbZone = _zone(Vector3(0.0, 0.0, 0.0), 0.2)
	var inner: ReverbZone = _zone(Vector3(1.0, 0.0, 0.0), 0.5, 1)
	assert_eq(ReverbZone.find_at(get_tree(), Vector3(0.5, 0.0, 0.0)), inner)
	assert_eq(ReverbZone.find_at(get_tree(), Vector3(-1.5, 0.0, 0.0)), outer)
	assert_null(ReverbZone.find_at(get_tree(), Vector3(0.0, 5.0, 0.0)))
	inner.rotation.y = PI / 4.0
	assert_true(inner.contains(Vector3(1.0, 0.0, 2.5)), "a turned box reaches along its diagonal")
	assert_false(inner.contains(Vector3(2.9, 0.0, 1.9)), "and not into its old corner")
