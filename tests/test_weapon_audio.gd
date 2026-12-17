extends GutTest

const WEAPON_SCENE: PackedScene = preload("res://src/weapons/weapon.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const ORIGIN: Vector3 = Vector3(0.0, 1.0, 0.0)
const PLACE: Vector3 = Vector3(3.0, 1.0, -2.0)
const DELTA: float = 1.0 / 60.0

var _data: WeaponData
var _weapon: Weapon
## The sound of every noise made, in order.
var _heard: Array[SoundSet] = []


func before_each() -> void:
	WorldOrigin.reset()
	_data = WeaponFixtures.steady()
	_data.id = &"test_weapon"
	_data.magazine_size = 2
	_data.reserve_ammo = 0
	_data.reload_seconds = 0.5
	_data.max_range = 30.0
	_data.sounds = WeaponSounds.new()
	_data.sounds.fire = SoundFixtures.sound(&"fire")
	_data.sounds.dry_fire = SoundFixtures.sound(&"dry")
	for at: float in [0.2, 0.6, 0.9]:
		var cue: ReloadCue = ReloadCue.new()
		cue.at = at
		cue.sound = SoundFixtures.sound(&"cue")
		_data.sounds.reload_cues.append(cue)
	_weapon = WEAPON_SCENE.instantiate()
	_weapon.data = _data
	add_child_autofree(_weapon)
	_weapon.global_position = PLACE
	_heard.clear()
	EventBus.noise_made.connect(_on_noise_made)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise_made)
	Combat.rounds.clear()
	for child: Node in get_tree().root.get_children():
		if child is Tracer or child is ImpactBurst:
			child.free()


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, _maker: int) -> void:
	_heard.append(sound)


func _cues() -> Array[SoundSet]:
	var cues: Array[SoundSet] = []
	for cue: ReloadCue in _data.sounds.reload_cues:
		cues.append(cue.sound)
	return cues


func test_a_shot_sounds_from_the_weapon_as_its_wielders_noise() -> void:
	watch_signals(EventBus)
	assert_true(_weapon.try_fire(ORIGIN, Vector3.FORWARD))
	assert_signal_emitted_with_parameters(
		EventBus, "noise_made", [_data.sounds.fire, PLACE, 1.0, _weapon.get_multiplayer_authority()]
	)
	assert_eq(_heard.size(), 1, "one shot, one sound")


func test_a_shot_another_peer_reports_sounds_the_same() -> void:
	var shot: Shot = Shot.create(ORIGIN, Vector3.FORWARD, 0.0, _data, 7)
	_weapon.show_remote_shot(shot)
	assert_eq(_heard, [_data.sounds.fire] as Array[SoundSet])


func test_an_empty_weapon_with_nothing_to_load_clicks_once_for_each_pull() -> void:
	# Physics steps are taken by hand: the wielder pulls the trigger once on
	# every step it is held.
	_weapon.set_physics_process(false)
	_weapon.ammo_in_magazine = 0
	for step: int in 5:
		_weapon.try_fire(ORIGIN, Vector3.FORWARD)
		_weapon._physics_process(DELTA)
	assert_eq(_heard, [_data.sounds.dry_fire] as Array[SoundSet], "held down: one click")
	_weapon._physics_process(DELTA)
	_weapon.try_fire(ORIGIN, Vector3.FORWARD)
	assert_eq(_heard.size(), 2, "let go and pulled again: another")


func test_an_empty_weapon_with_rounds_in_reserve_reloads_without_a_click() -> void:
	_weapon.ammo_in_magazine = 0
	_weapon.ammo_in_reserve = 5
	_weapon.try_fire(ORIGIN, Vector3.FORWARD)
	assert_true(_weapon.is_reloading())
	assert_false(_heard.has(_data.sounds.dry_fire))


func test_a_reload_sounds_each_of_its_cues_as_its_moment_passes() -> void:
	_weapon.ammo_in_magazine = 0
	_weapon.ammo_in_reserve = 5
	var cues: Array[SoundSet] = _cues()
	assert_true(_weapon.start_reload())
	await wait_seconds(_data.reload_seconds * 0.4)
	assert_eq(_heard, cues.slice(0, 1), "the first cue at a fifth of the way")
	await wait_seconds(_data.reload_seconds * 0.35)
	assert_eq(_heard, cues.slice(0, 2))
	await wait_seconds(_data.reload_seconds * 0.5)
	assert_eq(_heard, cues, "all three, in order, once each")
	assert_false(_weapon.is_reloading())


func test_a_reload_shown_for_another_peers_weapon_sounds_once_however_often_it_is_shown() -> void:
	for frame: int in 40:
		_weapon.show_reloading(true)
		await wait_physics_frames(1)
	assert_eq(_heard, _cues())
	_weapon.show_reloading(false)
	await wait_physics_frames(3)
	assert_eq(_heard.size(), 3, "ending it makes no sound")


func test_a_reload_cut_short_takes_its_remaining_cues_with_it() -> void:
	_weapon.show_reloading(true)
	await wait_seconds(_data.reload_seconds * 0.4)
	_weapon.show_reloading(false)
	await wait_seconds(_data.reload_seconds)
	assert_eq(_heard, _cues().slice(0, 1))


func test_the_rifle_has_every_sound_a_weapon_makes() -> void:
	var sounds: WeaponSounds = RIFLE.sounds
	assert_not_null(sounds.fire)
	assert_not_null(sounds.dry_fire)
	assert_not_null(sounds.fly_by)
	assert_gt(sounds.fire.hearing_radius, 100.0, "a shot carries a long way")
	assert_eq(sounds.reload_cues.size(), 3)
	var last: float = 0.0
	for cue: ReloadCue in sounds.reload_cues:
		assert_not_null(cue.sound)
		assert_gt(cue.at, last, "in order")
		assert_lt(cue.at, 0.95, "done before the reload is")
		last = cue.at
