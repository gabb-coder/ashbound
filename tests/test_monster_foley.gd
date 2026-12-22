extends SightCase
## What is heard of a monster: each state's sound as it is shown, the snap
## at the contact, nothing played late, paws by the ground they land on, and
## that its howl is a call other monsters answer while its own noise is not
## something they hunt.

const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const LUNGE: int = MonsterFixtures.LUNGE
const RAKE: int = MonsterFixtures.RAKE

## Every sound made: [id, loudness, canonical position, session time].
var _made_sounds: Array[Array] = []


func before_each() -> void:
	super.before_each()
	_made_sounds = []
	EventBus.noise_made.connect(_on_noise)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise)
	super.after_each()


func _on_noise(sound: SoundSet, at: Vector3, loudness: float, _maker: int) -> void:
	_made_sounds.append([String(sound.id), loudness, at, NetManager.session_time()])


## A monster that only does what the test tells it to.
func _still(archetype: MonsterArchetype = null) -> Monster:
	var monster: Monster = _monster(archetype)
	monster.get_node(^"Brain").process_mode = Node.PROCESS_MODE_DISABLED
	return monster


func _foley(monster: Monster) -> MonsterFoley:
	return monster.get_node(^"Foley") as MonsterFoley


## The ids made so far, less paws and breath.
func _voiced() -> Array[String]:
	var ids: Array[String] = []
	for made: Array in _made_sounds:
		if not made[0] in ["ashmaw_step", "ashmaw_step_hard", "ashmaw_breath"]:
			ids.append(made[0])
	return ids


## Tells the foley of a state as a replica does: started `late_by` s ago.
func _told(monster: Monster, state: int, late_by: float, aux: int = 0) -> void:
	_made_sounds.clear()
	monster.state = state
	monster.state_aux = aux
	monster.state_started_at = monster.pose_time - late_by
	monster.state_entered.emit(state, monster.state_started_at, Vector3.ZERO, aux, late_by)


func test_each_state_has_its_sound() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	var heavy: int = MonsterStateId.STAGGER_HEAVY
	for wanted: Array in [
		[MonsterStateId.Id.INVESTIGATE, 0, "ashmaw_huff"],
		[MonsterStateId.Id.HOWL, 0, "ashmaw_howl"],
		[MonsterStateId.Id.WINDUP, LUNGE, "ashmaw_inhale"],
		[MonsterStateId.Id.WINDUP, RAKE, "ashmaw_hiss"],
		[MonsterStateId.Id.STRIKE, LUNGE, "ashmaw_lunge"],
		[MonsterStateId.Id.STAGGER, heavy, "ashmaw_hurt"],
		[MonsterStateId.Id.DEAD, 0, "ashmaw_death"],
	]:
		_told(monster, wanted[0], 0.0, wanted[1])
		assert_eq(_voiced(), [wanted[2]] as Array[String])


func test_quiet_states_are_quiet() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	var called_off: int = MonsterStateId.RECOVER_CALLED_OFF
	for quiet: Array in [
		[MonsterStateId.Id.ROAM, 0], [MonsterStateId.Id.HUNT, 0],
		[MonsterStateId.Id.RECOVER, called_off], [MonsterStateId.Id.RECOVER, RAKE],
	]:
		_told(monster, quiet[0], 0.0, quiet[1])
		assert_eq(_voiced(), [] as Array[String])


func test_a_light_stagger_is_quieter_than_a_heavy_one() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	_told(monster, MonsterStateId.Id.STAGGER, 0.0, MonsterStateId.STAGGER_LIGHT)
	var light: float = _made_sounds[0][1]
	_told(monster, MonsterStateId.Id.STAGGER, 0.0, MonsterStateId.STAGGER_HEAVY)
	assert_lt(light, _made_sounds[0][1] as float)


func test_a_state_told_late_is_silent_and_a_windup_sooner() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	var late: float = monster.archetype.late_sound_tolerance
	var timed: float = monster.archetype.timed_sound_tolerance
	_told(monster, MonsterStateId.Id.HOWL, late - 0.02)
	assert_eq(_voiced(), ["ashmaw_howl"] as Array[String], "a little late is still heard")
	_told(monster, MonsterStateId.Id.HOWL, late + 0.02)
	assert_eq(_voiced(), [] as Array[String])
	_told(monster, MonsterStateId.Id.WINDUP, timed + 0.02, LUNGE)
	assert_eq(_voiced(), [] as Array[String], "a breath in that would run past the commit")


func test_the_jaws_snap_at_the_contact() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	monster.set_state(MonsterStateId.Id.STRIKE, Vector3.FORWARD, LUNGE)
	var due: float = monster.state_started_at + monster.archetype.attacks[LUNGE].contact_at
	await _frames_until(func() -> bool: return _voiced().has("ashmaw_snap"), 60)
	assert_between(monster.pose_time - due, 0.0, 1.5 / Engine.physics_ticks_per_second)


func test_a_strike_cut_short_never_snaps() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	monster.set_state(MonsterStateId.Id.STRIKE, Vector3.FORWARD, LUNGE)
	monster.set_state(MonsterStateId.Id.STAGGER, Vector3.ZERO, MonsterStateId.STAGGER_HEAVY)
	await wait_physics_frames(40)
	assert_false(_voiced().has("ashmaw_snap"))


func test_a_corpse_is_heard_as_it_sinks_and_not_by_a_late_joiner() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	archetype.corpse_seconds = 0.3
	var monster: Monster = _still(archetype)
	await wait_physics_frames(SETTLE_FRAMES)
	monster.damageable.set_health(0.0)
	await wait_physics_frames(28)
	assert_eq(_voiced(), ["ashmaw_death", "ashmaw_sink"] as Array[String])
	_told(monster, MonsterStateId.Id.DEAD, 5.0)
	await wait_physics_frames(4)
	assert_eq(_voiced(), [] as Array[String], "long since gone down")


func test_paws_sound_of_the_ground_and_louder_at_a_run() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	var figure: MonsterFigure = _foley(monster).figure
	_made_sounds.clear()
	figure.paw_landed.emit(STAND_AT, DIRT, 1.0)
	figure.paw_landed.emit(STAND_AT, STONE, monster.archetype.run_speed)
	figure.paw_landed.emit(STAND_AT, null, 1.0)
	assert_eq(_made_sounds.map(func(made: Array) -> String: return made[0]),
		["ashmaw_step", "ashmaw_step_hard"])
	assert_lt(_made_sounds[0][1] as float, _made_sounds[1][1] as float)


func test_searching_huffs_every_few_strides() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	_told(monster, MonsterStateId.Id.SEARCH, 0.0)
	var strides: int = monster.archetype.strides_per_huff_search
	for stride: int in strides * 2:
		_foley(monster).figure.strode.emit()
	assert_eq(_voiced(), ["ashmaw_huff", "ashmaw_huff"] as Array[String])


func test_only_searching_huffs_as_it_goes() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	_told(monster, MonsterStateId.Id.ROAM, 0.0)
	for stride: int in monster.archetype.strides_per_huff_search * 2:
		_foley(monster).figure.strode.emit()
	assert_eq(_voiced(), [] as Array[String])


func test_braking_on_its_paws_is_heard_to_skid() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	_made_sounds.clear()
	_foley(monster).figure.skidded.emit()
	assert_eq(_voiced(), ["ashmaw_skid"] as Array[String])


func test_breathing_is_heard_as_the_chest_falls() -> void:
	var monster: Monster = _still()
	_made_sounds.clear()
	_foley(monster).figure.breathed_out.emit(1.0)
	assert_eq(_made_sounds.map(func(made: Array) -> String: return made[0]), ["ashmaw_breath"])


func test_an_attack_broken_off_before_its_commit_breaks_off_its_breath() -> void:
	var monster: Monster = _still()
	await wait_physics_frames(SETTLE_FRAMES)
	watch_signals(EventBus)
	var commit: float = monster.archetype.attacks[LUNGE].commit_at
	monster.set_state(MonsterStateId.Id.WINDUP, Vector3.FORWARD, LUNGE)
	var made_at: Vector3 = _made_sounds.back()[2]
	await wait_seconds(commit * 0.4)
	monster.set_state(MonsterStateId.Id.STAGGER, Vector3.ZERO, MonsterStateId.STAGGER_HEAVY)
	var inhale: SoundSet = monster.archetype.attacks[LUNGE].telegraph_sound
	assert_signal_emitted_with_parameters(EventBus, "noise_cut", [inhale, made_at])
	monster.set_state(MonsterStateId.Id.WINDUP, Vector3.FORWARD, LUNGE)
	await wait_seconds(commit + 0.1)
	monster.set_state(MonsterStateId.Id.STAGGER, Vector3.ZERO, MonsterStateId.STAGGER_HEAVY)
	assert_signal_emit_count(EventBus, "noise_cut", 1, "one that ended by itself is left alone")


func test_every_sound_is_there_and_only_the_howl_draws_monsters() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	var sets: Array[SoundSet] = []
	for property: Dictionary in archetype.sounds.get_property_list():
		if property["class_name"] == &"SoundSet":
			sets.append(archetype.sounds.get(property["name"]))
	for attack: MonsterAttack in archetype.attacks:
		sets.append_array([attack.telegraph_sound, attack.strike_sound, attack.contact_sound])
	assert_eq(sets.size(), 9 + 6)
	for sound: SoundSet in sets:
		assert_not_null(sound)
		if sound == null:
			continue
		var kind: Percept.Kind = NoiseRules.classify(sound, archetype.perception)
		var wanted: Percept.Kind = Percept.Kind.NONE
		if sound.id == &"ashmaw_howl":
			wanted = Percept.Kind.CALL
		assert_eq(kind, wanted, String(sound.id))


func test_a_telegraph_lasts_exactly_to_the_commit() -> void:
	for attack: MonsterAttack in MonsterFixtures.ashmaw().attacks:
		for layer: SoundLayer in attack.telegraph_sound.layers:
			assert_eq(layer.pitch_variation_semitones, 0.0, "pitch would move its end")
			for stream: AudioStream in layer.streams:
				assert_almost_eq(stream.get_length(), attack.commit_at, 0.001)
