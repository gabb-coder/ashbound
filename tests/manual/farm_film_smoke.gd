extends "res://tests/manual/story_net_smoke.gd"
## One peer of the check of Cold Acre's animals over the network. Run it
## through farm_film_smoke.sh.
##
## The host stands at the ledge, 80 m off, the first guest in the kitchen
## among the animals. The host has the water house ring, later kills one of
## them, and leaves. Every peer logs the animals it has twice a second. The
## chapter's director has no part in it: who decides the story starts them.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const TIN: SoundSet = preload("res://src/audio/sets/impact_tin.tres")
const MIDDLE: Vector3 = Vector3(-620, 14, -600)
const LEDGE: Vector2 = Vector2(75, -5)
## Near enough for the animals to be put there, too far to see them.
const FAR_OFF: Vector2 = Vector2(175, -5)
const KITCHEN: Vector2 = Vector2(9.8, -6)
const BYRE: Vector2 = Vector2(30, -25)
const WATER_WALL: Vector3 = Vector3(-30.5, 1.5, -13.4)
const KILLED: int = 9
const FULL_HEALTH: float = 100.0
## Long enough for all to have settled down after a change, s.
const PLACED_SECONDS: float = 6.0
const RING_EVERY: float = 9.0

## Strokes of digging heard so far.
var _strokes: int = 0


func _ready() -> void:
	EventBus.noise_made.connect(func(sound: SoundSet, _at: Vector3, _loud: float, _by: int) -> void:
		if sound.id == &"ashmaw_dig":
			_strokes += 1
	)
	EventBus.story_loaded.connect(_furnish)
	super()
	EventBus.session_ended.connect(func(_reason: StringName) -> void:
		if _options.has("goes-on"):
			# Alone: it walks up to the farm again, from where nobody would see
			# an animal appear.
			var me: int = NetManager.local_player_id()
			_at(_now() + PLACED_SECONDS, func() -> void: _send(me, FAR_OFF))
			_at(_now() + PLACED_SECONDS * 2.0, func() -> void: _send(me, LEDGE))
			_at(_now() + PLACED_SECONDS * 3.0, _finish)
		else:
			_at(_now() + TICK_SECONDS, _finish))


## The host leads: each part begins when the one before is done, however long
## a computer takes to load. farm_film_smoke.sh reads when from its log.
func _host() -> void:
	EventBus.player_joined.connect(func(peer_id: int) -> void:
		if peer_id != NetManager.HOST_PEER_ID:
			_guests.append(peer_id)
	)
	if not Story.start_story(&"ch2"):
		_log("cannot_start")
	await EventBus.story_loaded
	if NetManager.host_game(_port()) != OK:
		_log("cannot_host")
	await _guest_there(0)
	_send(NetManager.HOST_PEER_ID, LEDGE)
	# As when all have fallen and get up again: they are at their spots
	# whoever is there.
	_standing().start_over()
	await _wait(1.0)
	_send(_guests[0], KITCHEN)
	await _wait(PLACED_SECONDS)
	_log("placed")
	# It rings on while the late one loads.
	_ring()
	await _guest_there(1)
	_send(_guests[1], BYRE)
	await _wait(PLACED_SECONDS)
	_log("all_dig")
	await _wait(TICK_SECONDS * 2.0)
	var doomed: Monster = _animals().get_animal(KILLED)
	Combat.damage_target(doomed.get_target_id(), 1000.0, &"body", _guests[0])
	await _wait(PLACED_SECONDS * 0.5)
	_log("killed")
	# The logs' clocks are up to a second apart.
	await _wait(PLACED_SECONDS * 0.5)
	NetManager.leave_game()


func _ring() -> void:
	Sounds.make(TIN, MIDDLE + WATER_WALL)
	_at(_now() + RING_EVERY, _ring)


## Until guest `index` has joined and had time to see the farm.
func _guest_there(index: int) -> void:
	while _guests.size() <= index:
		await get_tree().process_frame
	await _wait(PLACED_SECONDS)


func _wait(seconds: float) -> void:
	var over: float = _now() + seconds
	while _now() < over:
		await get_tree().process_frame


func _finish() -> void:
	SmokeExit.quit(get_tree())


## The farm's solids, until the farm itself has them, and on the peer that
## decides, its animals.
func _furnish() -> void:
	await get_tree().physics_frame
	var acre: Node3D = get_node(^"Main").find_child("ColdAcre", true, false)
	if acre.find_children("*", "StaticBody3D", true, false).is_empty():
		acre.add_child(SOLIDS.instantiate())
	if Story.is_host():
		_standing().start()


## Puts peer `peer_id` at `offset`, as if it had been revived there.
func _send(peer_id: int, offset: Vector2) -> void:
	var at: Vector3 = MIDDLE + Vector3(offset.x, 0.15, offset.y)
	at.y = maxf(at.y, ChunkManager.active.ground_height(at) + 0.05)
	Combat.player_health._respawn.rpc(peer_id, at, FULL_HEALTH, 0.0)


func _animals() -> StoryPacks:
	return get_node(^"Main").find_child("FarmAnimals", true, false).get_node(^"Animals")


func _standing() -> StoryStandingPack:
	return _animals().get_node(^"../Standing")


func _log(event: String) -> void:
	var players: PlayerSpawner = get_node(^"Main/Players")
	var player: Player = players.get_local_player()
	var at: Vector3 = player.get_world_position() - MIDDLE if player != null else Vector3.ZERO
	print("SMOKE label=%s event=%s t=%.2f story=%s host=%s at=%.0f,%.0f hp=%.0f strokes=%d %s end" % [
		_label, event, _now(), Story.is_active(), Story.is_host(), at.x, at.z,
		Combat.player_health.get_health(NetManager.local_player_id()), _strokes, _describe_animals(),
	])


## Each as aN=state.aux and pN=x,z in the farm's frame, m.
func _describe_animals() -> String:
	var texts: PackedStringArray = []
	for monster: Monster in Combat.enemies.get_monsters():
		var off: Vector3 = monster.get_world_position() - MIDDLE
		var number: int = monster.roster_number
		texts.append("a%d=%s.%d p%d=%.2f,%.2f" % [
			number, MonsterStateId.Id.keys()[monster.state], monster.state_aux, number, off.x, off.z])
	texts.sort()
	texts.append("count=%d" % texts.size())
	return " ".join(texts)
