extends RefCounted
## For story_acre_smoke.gd: what the host and the guests do in each part of
## the check, one thing after another. Each waits for what happens, never for
## a clock.

const TICK_SECONDS: float = 0.5
## Once all are in, and between two things the host does, s.
const SETTLE: float = 3.0
## The last to come is still loading when it is counted in, and then does
## what it does first, s.
const GUESTS_SETTLE: float = 12.0
## How long one walks after being put somewhere, s.
const WALK_SECONDS: float = 5.0
## So that the dead one is dead soon, s; and dead for as long as it takes.
const QUICK_END: float = 1.0
const LONG_WAIT: float = 60.0
## Kills anyone, hp; and what the animals are given before they are to be
## whole again.
const DEADLY: float = 1000.0
const HARM: float = 40.0
## With the one who comes late.
const EVERYONE: int = 3
const MEN_SHOT_DOWN: Array[StringName] = [&"man.two", &"man.three", &"man.five"]

## The scene this is about (story_acre_smoke.gd).
var _peer: Node
var _acre: RefCounted
var _options: Dictionary[String, String] = {}
var _part: String = ""
## Host: in the order they came.
var _guests: Array[int] = []


func _init(peer: Node, acre: RefCounted, options: Dictionary[String, String]) -> void:
	_peer = peer
	_acre = acre
	_options = options
	_part = options.get("part", "")


func host(port: int) -> void:
	EventBus.player_joined.connect(func(peer_id: int) -> void:
		if peer_id != NetManager.HOST_PEER_ID:
			_guests.append(peer_id))
	var step: StringName = StringName(_options.get("step", "peg"))
	var is_first: bool = _part in ["on", "wander"]
	var begins: StoryState = StoryState.new_story(&"ch1") if is_first else AcreStates.at(step)
	begins.apply({StoryState.STEP: step})
	if _part == "join":
		for man: StringName in MEN_SHOT_DOWN:
			begins.apply({man: &"down"})
	# The main scene is still being put up.
	await _wait(TICK_SECONDS)
	Story.continue_from(begins)
	await EventBus.story_loaded
	AcreStandIns.fill(_peer.level())
	if NetManager.host_game(port) != OK:
		_peer.log_event("cannot_host")
	while GameState.player_count() < int(_options.get("players", "2")):
		await _wait(TICK_SECONDS)
	await _wait(GUESTS_SETTLE)
	_peer.log_event("all_in")
	await call("_host_" + _part)
	# The host's going would send the others into a scene of their own.
	while NetManager.is_online() and GameState.player_count() > 1:
		await _wait(TICK_SECONDS)
	_peer.finish("finished")


## Everyone reads the end card; the first guest dies behind it.
func _host_on() -> void:
	Combat.player_health.settings.bleed_out_seconds = QUICK_END
	Combat.player_health.settings.respawn_seconds = LONG_WAIT
	await _shoot_a_little()
	Story.change({StoryState.STEP: EndCard.LAST_STEP})
	await _wait(SETTLE)
	Combat.player_health.damage(_guests[0], DEADLY, Vector3.ZERO, &"claw")
	await EventBus.player_died
	await _wait(SETTLE)
	_peer.log_event("goes_on")
	StoryChapters.go_on()
	await _walk_a_little()


## The guest is put up the valley, at --at=x,z, as one who has walked there.
func _host_wander() -> void:
	var at: PackedStringArray = _options.get("at", "0,0").split(",")
	var place: Vector3 = Vector3(float(at[0]), 0.0, float(at[1]))
	ChunkManager.active.require(place)
	place.y = ChunkManager.active.ground_height(place)
	Story.change({StoryState.STEP: EndCard.LAST_STEP})
	Combat.player_health.bring(_guests[0], place)
	await _wait(GUESTS_SETTLE)
	StoryChapters.go_on()
	await _wait(WALK_SECONDS)
	_peer.log_event("there")
	await _wait(SETTLE)


## It stands by the sledge in the yard, some 900 m from the farm.
func _host_apart() -> void:
	var sledge: Vector3 = WorldOrigin.to_world(_peer.level().get_place(&"sledge").global_position)
	Combat.player_health.bring(NetManager.local_player_id(), sledge + Vector3(3.0, 0.0, 2.0))


## Whoever comes next finds the wind blowing.
func _host_join() -> void:
	Story.change({&"coat": &"seen", &"note.tag": &"read", StoryState.STEP: &"wind"})
	await _wait(SETTLE)
	_peer.log_event("wind_blows")


func _host_left() -> void:
	NetManager.leave_game()


## Both walk into the yard and let it happen; with no animals there yet, it
## happens all the same.
func _host_fall() -> void:
	_acre.way = "fall"
	_peer.plays = true
	for monster: Monster in Combat.enemies.get_monsters():
		monster.damageable.health -= HARM
	if Combat.enemies.get_monsters().is_empty():
		_peer.log_event("stand_ins")
		await _wait(LONG_WAIT / 3.0)
		for peer_id: int in GameState.get_player_ids():
			Combat.player_health.damage(peer_id, DEADLY, Vector3.ZERO, &"claw")
	await EventBus.player_respawned
	_peer.plays = false
	await _wait(TICK_SECONDS)
	_peer.log_event("whole:%d" % Combat.enemies.get_monsters().filter(func(monster: Monster) -> bool:
		return monster.damageable.health == monster.damageable.max_health).size())
	await _walk_a_little()


func be_a_guest(role: String) -> void:
	while Story.state.flag(StoryState.STEP) == &"" or _peer.level() == null:
		await _wait(TICK_SECONDS)
	AcreStandIns.fill(_peer.level())
	await _wait(SETTLE)
	_peer.log_event("settled")
	match _part:
		"on":
			await _shoot_a_little()
			if role == "menu":
				EventBus.menu_requested.emit()
			await EventBus.player_respawned
			await _walk_a_little()
		"wander":
			await EventBus.player_respawned
			await _wait(SETTLE)
			_peer.log_event("wandered")
			await EventBus.player_respawned
			await _wait(WALK_SECONDS)
			_peer.log_event("there")
		"apart":
			_peer.plays = true
			while Story.state.flag(StoryState.STEP) != &"note":
				await _wait(TICK_SECONDS)
		"left":
			await EventBus.story_loaded
			AcreStandIns.fill(_peer.level())
			_peer.plays = true
			while Story.state.flag(StoryState.STEP) != EndCard.LAST_STEP:
				await _wait(TICK_SECONDS)
		"fall":
			_acre.way = "fall"
			_peer.plays = true
			await EventBus.player_respawned
			_peer.plays = false
			await _walk_a_little()
		"join":
			while Story.state.flag(StoryState.STEP) != &"wind":
				await _wait(TICK_SECONDS)
			while role == "early" and GameState.player_count() < EVERYONE:
				await _wait(TICK_SECONDS)
			await _wait(GUESTS_SETTLE)
	_peer.finish("finished")


## As one does who has just been put somewhere; whoever is in the menu cannot.
func _walk_a_little() -> void:
	await _wait(SETTLE)
	_peer.log_event("there")
	_peer.plays = true
	await _wait(WALK_SECONDS)
	_peer.plays = false
	_peer.log_event("walked")
	await _wait(SETTLE)


## So that there is something to fill up again.
func _shoot_a_little() -> void:
	_peer.shoots = true
	await _wait(SETTLE)
	_peer.log_event("shot")
	_peer.shoots = false


func _wait(seconds: float) -> void:
	await _peer.get_tree().create_timer(seconds).timeout
