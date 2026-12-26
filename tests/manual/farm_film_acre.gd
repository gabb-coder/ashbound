extends Node
## One scripted player among Cold Acre's blind fetchers, in the real main
## scene: it does what a person at the desk could (story_walkthrough_player.gd),
## this logs what the animals make of it, and films it. The chapter's director
## has no part in it: this starts the animals itself. Run it through
## farm_film_acre.sh.
##
## User arguments (after `--`): --play=NAME (farm_film_acre_plays.gd), --stills=FOLDER,
## --every=SECONDS, --eye=player|yard|barn|east|water|house|follow (whose eyes the film
## has), --from=SECONDS, --until=SECONDS, --seed=N (of the animals' own chance).

const Plays := preload("res://tests/manual/farm_film_acre_plays.gd")
const Hand := preload("res://tests/manual/farm_film_acre_hand.gd")
const BangGusts := preload("res://tests/manual/farm_film_acre_gusts.gd")
const Eye := preload("res://tests/manual/farm_film_acre_eye.gd")
const ROOF: SoundSet = preload("res://src/audio/sets/impact_tin_roof.tres")
const MIDDLE: Vector3 = Vector3(-620, 14, -600)
const NUMBERS: PackedInt32Array = [7, 8, 9]
const SHEET: Vector3 = Vector3(-9.5, 5, 29)

var options: Dictionary[String, String] = {"play": "careful", "every": "0.5", "from": "0", "until": "120", "eye": "player"}
var walker: Hand = Hand.new()
var gusts: BangGusts = BangGusts.new()
var animals: StoryPacks
## How long it has run, s: a drawn frame takes far longer than it lasts.
var seconds: float = 0.0
var plays_from: float = INF
var shots: int = 0
var _plays: Plays = Plays.new(self)
var _standing: StoryStandingPack
var _hp: float = -1.0
var _is_over: bool = false

## The story starts in a fresh one.
var main: Node:
	get:
		return get_tree().get_first_node_in_group(StoryLauncher.MAIN_GROUP)


func _ready() -> void:
	process_physics_priority = -100
	for argument: String in OS.get_cmdline_user_args():
		options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	await _plays.until(func() -> bool: return seconds > 1.0)
	Story.start_story(&"ch2")
	await EventBus.story_loaded
	await _plays.until(func() -> bool: return get_player() != null)
	animals = main.find_child("FarmAnimals", true, false).get_node(^"Animals")
	_standing = main.find_child("FarmAnimals", true, false).get_node(^"Standing")
	EventBus.noise_made.connect(_on_noise)
	EventBus.player_downed.connect(func(_peer: int) -> void: note("downed"))
	EventBus.story_changed.connect(func(key: StringName, value: Variant) -> void:
		if String(key).begins_with("fetcher"):
			note("%s:%s" % [key, value]))
	if options.has("stills"):
		var eye: Eye = Eye.new()
		eye.film = self
		add_child(eye)
		eye.take()
	get_player().place(place_of(Plays.TAG if options["play"] in ["wind", "rash"] else Plays.LEDGE))
	await _plays.until(func() -> bool: return not (main.get_node(^"GroundVeil") as GroundVeil).is_down())
	_standing.start()
	_standing.start_over()
	await _plays.until(func() -> bool: return here().size() == 3)
	walker.map = _standing.animals.packs.baker
	for monster: Monster in here():
		if options.has("seed"):
			MonsterBrain.of(monster).rng.seed = int(options["seed"]) + monster.roster_number
		monster.state_entered.connect(_on_state.bind(monster))
	plays_from = seconds
	note("starts")
	await _plays.call("play_" + options["play"])
	note("ends")
	_finish()


## The states run on the session's clock, which is set to the film's own.
func _physics_process(delta: float) -> void:
	seconds += delta
	var now: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(now, seconds, now)
	var player: Player = get_player()
	if player != null:
		walker.take(player)
	for bang: int in gusts.take_due(seconds):
		Sounds.make(ROOF, MIDDLE + SHEET)
	var hp: float = Combat.player_health.get_health(NetManager.local_player_id())
	if hp < _hp:
		note("hurt", "hp=%.0f" % hp)
	_hp = hp
	if seconds - plays_from > float(options["until"]):
		note("out_of_time")
		_finish()


func _on_noise(sound: SoundSet, at: Vector3, _loudness: float, _maker: int) -> void:
	if sound == ROOF:
		gusts.note_bang(seconds)
		note("bang", "until=%.1f" % (gusts.ends_at - plays_from))
	elif String(sound.id).begins_with("impact_tin"):
		note("tin", "at=%.1f,%.1f" % [at.x - MIDDLE.x, at.z - MIDDLE.z])
	elif sound.id == &"rifle_fire":
		shots += 1
		note("shot")


func _on_state(state: int, _at_: float, _param: Vector3, aux: int, _late: float, who: Monster) -> void:
	var off: Vector3 = who.get_world_position() - MIDDLE
	note("%d:%s" % [who.roster_number, MonsterStateId.Id.keys()[state]], "aux=%d at=%.0f,%.0f off=%.0f" % [
		aux, off.x, off.z, distance_to(who)])


func note(event: String, details: String = "") -> void:
	if event.ends_with("ROAM") and details.begins_with("aux=0") and hunting() == 0 and digging() == 0:
		return
	var player: Player = get_player()
	var at: Vector3 = player.get_world_position() - MIDDLE if player != null else Vector3.ZERO
	print("acre: %6.1f %s %s me=%.0f,%.0f hp=%.0f" % [
		seconds - plays_from, event, details, at.x, at.z, _hp])


func _finish() -> void:
	if not _is_over:
		_is_over = true
		get_tree().quit()


func here() -> Array[Monster]:
	var found: Array[Monster] = []
	for number: int in NUMBERS:
		if animals.get_animal(number) != null:
			found.append(animals.get_animal(number))
	return found


func digging() -> int:
	return here().filter(func(monster: Monster) -> bool:
		return monster.state == MonsterStateId.Id.DIG and monster.state_aux != 0).size()


func hunting() -> int:
	return here().filter(func(m: Monster) -> bool: return m.state in PackCueHerd.HUNTING).size()


func distance_to(monster: Monster) -> float:
	return monster.get_world_position().distance_to(get_player().get_world_position())


func is_alive() -> bool:
	return Combat.player_health.get_condition(NetManager.local_player_id()) == PlayerCondition.Kind.ALIVE


func place_of(offset: Vector2) -> Vector3:
	var at: Vector3 = MIDDLE + Vector3(offset.x, 0, offset.y)
	return Vector3(at.x, ChunkManager.active.ground_height(at), at.z)


func get_player() -> Player:
	return null if main == null else (main.get_node(^"Players") as PlayerSpawner).get_local_player()
