extends Node
## One scripted player goes through Chapter 1 from its start to its end card,
## in the real main scene, doing only what a real one can
## (story_walkthrough_player.gd). Run it through story_walkthrough.sh, which
## reads what this logs.
##
## It walks in; drops Corrie before touching a lid, which should bring
## nobody; then takes a lid to each vent, packs it, and stops to shoot
## whatever comes until that turns for home; watches Peg; and is done when
## the end card is up. Whatever the story level still lacks is stood in for
## (story_walkthrough_yard.gd), and the log says so.
##
## User arguments (after `--`): --until=SECONDS, --fall-at=STEP (it lets the
## animals of that step have it, once), --carry-on-at=STEP (goes on from a
## copy of the state in a fresh scene, as someone left by their host does;
## `lid_six:set` waits for that step's vent to be set), --press-e (real
## presses of E instead of Story.request_hold()).
##
## Still to be written: from 600 m out with 20 health; free roam, story, free
## roam.

const Walker: GDScript = preload("res://tests/manual/story_walkthrough_player.gd")
const Yard: GDScript = preload("res://tests/manual/story_walkthrough_yard.gd")
const LIDS: Array[StringName] = [&"lid.a", &"lid.b", &"lid.c"]
const VENTS: Dictionary[StringName, StringName] = {
	&"lid_two": &"vent.two", &"lid_five": &"vent.five", &"lid_six": &"vent.six",
}
const MILLISECONDS_PER_SECOND: float = 1000.0
const TICK_SECONDS: float = 5.0
## Where it shoots Corrie from, with nothing in the way, and at what of him.
const PRACTICE_FROM: Vector3 = Vector3(3.0, 0.0, 3.0)
const CORRIE: Vector3 = Vector3(0.0, 1.0, -10.0)
const CORRIE_PATH: NodePath = ^"Main/Sandbox/DummyNear/Damageable"
const PEG_PATH: NodePath = ^"Main/Sandbox/DummyBehindWall"
## How long it waits for what the shot may bring, s.
const PRACTICE_WAIT: float = 8.0
## It shoots at animals this near, m, at this height of them, m.
const FIGHT_RANGE: float = 45.0
const CHEST: float = 0.7
## Fewer rounds than this and it goes for more, between fights.
const FEW_ROUNDS: int = 45
## How near it walks to what it works at, m.
const AT_HAND: float = 1.2
const NEAR_SLEDGE: float = 4.0

var _options: Dictionary[String, String] = {}
var _walker: RefCounted = Walker.new()
var _level: Node
var _is_playing: bool = false
var _practised_at: float = INF
var _has_fallen: bool = false
var _has_carried_on: bool = false
var _next_tick: float = 0.0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
	_walker.press_e = _options.has("press-e")
	EventBus.story_loaded.connect(_on_story_loaded)
	EventBus.story_step_changed.connect(func(_chapter: StringName, step: StringName) -> void:
		_log("step:%s" % step))
	EventBus.story_changed.connect(_on_story_changed)
	EventBus.story_line_started.connect(func(line: StringName, _at: float) -> void:
		_log("line:%s" % line))
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.player_downed.connect(func(_peer_id: int) -> void: _log("downed"))
	EventBus.player_died.connect(func(_peer_id: int) -> void: _has_fallen = true)
	EventBus.player_respawned.connect(func(_peer_id: int, _at: Vector3) -> void: _log("woke"))
	if not Story.start_story():
		_finish("cannot_start")


func _physics_process(_delta: float) -> void:
	if _now() >= _next_tick:
		_next_tick = _now() + TICK_SECONDS
		_log("tick")
	if _now() >= float(_options.get("until", "600")):
		_finish("out_of_time")
	var player: Player = _local_player()
	if not _is_playing or player == null:
		return
	_walker.take(player)
	if Combat.player_health.get_condition(NetManager.local_player_id()) != PlayerCondition.Kind.ALIVE:
		_walker.let_go()
	elif not _fight():
		_walker.cease_fire()
		_play(Story.state.flag(&"step"))
	_carry_on_when_asked()


func _play(step: StringName) -> void:
	match step:
		&"walk_in":
			_walker.go_to(_place(&"sledge"), NEAR_SLEDGE)
		&"lid_two", &"lid_five", &"lid_six":
			if step != &"lid_two" or _has_practised():
				_work_on(VENTS[step])
		&"peg":
			_walker.let_go()
			_walker.look_at_point(_place(&"peg") + Vector3.UP)
		&"end_card":
			_finish("finished")


## Drops Corrie before the first lid, and waits. True once that is over.
func _has_practised() -> bool:
	var corrie: Damageable = get_node(CORRIE_PATH)
	if _practised_at == INF:
		if not _walker.go_to(PRACTICE_FROM, AT_HAND):
			return false
		if corrie.is_alive():
			_walker.shoot(CORRIE)
			return false
		_practised_at = _now()
		_log("practised")
	return _now() >= _practised_at + PRACTICE_WAIT


## One tick of getting a lid to `vent` and sealing it.
func _work_on(vent: StringName) -> void:
	match Story.state.flag(vent):
		&"open":
			if Story.carried_by(NetManager.local_player_id()) != &"":
				_hold("set." + vent)
			elif _walker.ammunition() < FEW_ROUNDS:
				_hold("ammo")
			else:
				_hold("take." + _free_lid())
		&"set":
			if not _waits_to_fall():
				_hold("pack." + vent)
		_:
			_walker.let_go()


func _hold(id: String) -> void:
	var thing: Holdable = _level.call(&"get_holdable", StringName(id))
	if thing != null and _walker.go_to(WorldOrigin.to_world(thing.global_position), AT_HAND):
		_walker.hold(thing)


func _free_lid() -> StringName:
	for lid: StringName in LIDS:
		var is_used: bool = VENTS.values().any(func(vent: StringName) -> bool:
			var is_on: bool = Story.state.flag(vent) != &"open"
			return is_on and Story.state.flag(StringName(vent + ".lid")) == lid)
		if not is_used:
			return lid
	return &""


## Shoots at the nearest animal it sees that is after it. False for none.
func _fight() -> bool:
	if _waits_to_fall():
		return false
	var space: PhysicsDirectSpaceState3D = _local_player().get_world_3d().direct_space_state
	var eyes: Vector3 = _walker.eyes()
	var nearest: float = FIGHT_RANGE
	var target: Vector3 = Vector3.INF
	for monster: Monster in Combat.enemies.get_monsters():
		if not monster.damageable.is_alive() or monster.has_given_up():
			continue
		if monster.state == MonsterStateId.Id.ROAM:
			continue
		var chest: Vector3 = monster.get_world_position() + Vector3.UP * CHEST
		if eyes.distance_to(chest) >= nearest:
			continue
		if not WorldRay.is_blocked(space, WorldOrigin.to_local(eyes), WorldOrigin.to_local(chest)):
			nearest = eyes.distance_to(chest)
			target = chest
	if not target.is_finite():
		return false
	_walker.stop_holding()
	if Story.carried_by(NetManager.local_player_id()) != &"":
		_walker.put_down()
	_walker.shoot(target)
	return true


func _waits_to_fall() -> bool:
	return _options.get("fall-at", "") == Story.state.flag(&"step") and not _has_fallen


func _carry_on_when_asked() -> void:
	var asked: PackedStringArray = String(_options.get("carry-on-at", "")).split(":")
	var step: StringName = Story.state.flag(&"step")
	if _has_carried_on or asked[0] != step:
		return
	if asked.size() > 1 and Story.state.flag(VENTS.get(step, &"")) != asked[1]:
		return
	_has_carried_on = true
	_is_playing = false
	_walker.let_go()
	_log("carries_on")
	if not Story.continue_from(Story.state.copy()):
		_finish("cannot_carry_on")


func _on_story_loaded() -> void:
	($Main/LobbyMenu as LobbyMenu).set_open(false)
	_level = ($Main/Sandbox/StoryLevelLoader as StoryLevelLoader).get_level()
	_stand_in_for_what_is_missing()
	_is_playing = true
	_log("loaded")


func _stand_in_for_what_is_missing() -> void:
	var real_level: Node = _level
	if not real_level.has_method(&"get_holdable"):
		var yard: Node3D = Yard.new()
		_level.add_child(yard)
		yard.call(&"add_peg", get_node(PEG_PATH))
		_level = yard
		_log("stand_in:yard")
	if not real_level.has_node(^"Packs"):
		_add_to(real_level, StoryPacks.new(), "Packs")
	if not real_level.has_node(^"Director"):
		_add_to(real_level, StoryDirector.new(), "Director")


func _add_to(level: Node, part: Node, part_name: String) -> void:
	part.name = part_name
	level.add_child(part)
	_log("stand_in:%s" % part_name)


func _on_story_changed(key: StringName, value: Variant) -> void:
	if value is StringName and value == StoryCue.FIRED:
		_log(String(key))
	elif String(key).begins_with("vent.") and value is StringName:
		_log("%s:%s" % [key, value])
	elif String(key).begins_with("fetcher.") or key == &"peg":
		_log("%s:%s" % [key, value])


## Whether any of an animal that comes in could be seen from where it stands.
func _on_enemy_spawned(id: int, _kind: StringName, at: Vector3) -> void:
	var player: Player = _local_player()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var seen: bool = false
	for height: float in [0.3, 1.0]:
		var point: Vector3 = WorldOrigin.to_local(at + Vector3.UP * height)
		seen = seen or not WorldRay.is_blocked(space, player.get_eye_position(), point)
	_log("spawned", "id=%d seen=%s away=%.0f" % [id, seen, player.get_world_position().distance_to(at)])


func _place(id: StringName) -> Vector3:
	for place: Node3D in get_tree().get_nodes_in_group(&"story_place"):
		var its_id: Variant = place.get(&"place_id")
		if (its_id if its_id != null else place.get_meta(&"place_id", &"")) == id:
			return WorldOrigin.to_world(place.global_position)
	return Vector3.ZERO


func _local_player() -> Player:
	var main: Node = get_node_or_null(^"Main")
	return (main.get_node(^"Players") as PlayerSpawner).get_local_player() if main != null else null


func _finish(how: String) -> void:
	_log(how)
	_walker.let_go()
	_is_playing = false
	set_physics_process(false)
	SmokeExit.quit(get_tree())


func _now() -> float:
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND


func _log(event: String, details: String = "") -> void:
	var player: Player = _local_player()
	var at: Vector3 = player.get_world_position() if player != null else Vector3.INF
	print("SMOKE event=%s t=%.2f step=%s animals=%d hp=%.0f fallen=%d corrie=%d carries=%s at=%.0f,%.0f %s end" % [
		event, _now(), Story.state.flag(&"step"), Combat.enemies.get_monsters().size(),
		Combat.player_health.get_health(NetManager.local_player_id()),
		Story.state.count(&"crew.fallen"), Story.state.count(&"knocked.corrie"),
		Story.carried_by(NetManager.local_player_id()), at.x, at.z, details,
	])
