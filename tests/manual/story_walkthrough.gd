extends Node
## One scripted player goes through Chapter 1 from the start screen to its
## end card and back, in the real main scene, doing only what a real one can
## (story_walkthrough_player.gd, story_walkthrough_desk.gd). Run it through
## story_walkthrough.sh, which reads what this logs.
##
## It presses STORY; walks in; drops Corrie before touching a lid, which
## should bring nobody; then takes a lid to each vent, packs it, and stops to
## shoot whatever comes until that turns for home; watches Peg; and answers
## the end card.
##
## User arguments (after `--`): --until=SECONDS, --fall-at=STEP (it lets the
## animals of that step have it, once), --carry-on-at=STEP (goes on from a
## copy of the state in a fresh scene, as someone left by their host does;
## `lid_six:set` waits for that step's vent to be set), --from-far (is a long
## way out and hurt when it presses STORY), --free-at=STEP (goes back to free
## roam then), --stop-at=STEP, --stay (in the yard, at the end card),
## --stills=FOLDER and --every=SECONDS (story_walkthrough_film.gd).

const Walker: GDScript = preload("res://tests/manual/story_walkthrough_player.gd")
const Work: GDScript = preload("res://tests/manual/story_walkthrough_work.gd")
const Desk: GDScript = preload("res://tests/manual/story_walkthrough_desk.gd")
const Film: GDScript = preload("res://tests/manual/story_walkthrough_film.gd")
const MILLISECONDS_PER_SECOND: float = 1000.0
const TICK_SECONDS: float = 5.0
## Where it shoots Corrie from, with nothing in the way, and at what of him.
const PRACTICE_FROM: Vector3 = Vector3(3.0, 0.0, 3.0)
const CORRIE: Vector3 = Vector3(0.0, 1.0, -10.0)
const CORRIE_PATH: NodePath = ^"Main/Sandbox/DummyNear/Damageable"
## How long it waits for what the shot may bring, s.
const PRACTICE_WAIT: float = 8.0
## How near it walks to where it shoots from, m.
const AT_HAND: float = 1.2
const NEAR_SLEDGE: float = 4.0
## Before it touches the start screen, s: the yard's animals are there then.
const LOOK_FIRST: float = 6.0

var _options: Dictionary[String, String] = {}
var _walker: RefCounted = Walker.new()
var _work: RefCounted = Work.new(_walker)
var _desk: RefCounted
var _level: StoryLevel
var _is_playing: bool = false
var _practised_at: float = INF
var _has_fallen: bool = false
var _has_carried_on: bool = false
var _next_tick: float = 0.0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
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
	_desk = Desk.new($Main.get_parent())
	if _options.has("stills"):
		add_child(Film.new(_options["stills"], float(_options.get("every", "4"))))
	await get_tree().create_timer(LOOK_FIRST).timeout
	_log("yard", _desk.describe_yard())
	if _options.has("from-far"):
		_desk.go_far_and_get_hurt(_local_player())
		await get_tree().create_timer(1.0).timeout
	_log("starts", "origin=%.0f" % WorldOrigin.to_world(Vector3.ZERO).length())
	_desk.press_button("Story")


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
	var step: StringName = Story.state.flag(&"step")
	if step == _options.get("stop-at", ""):
		_finish("stopped")
	elif step == _options.get("free-at", ""):
		_go_back_to_free_roam()
	elif Combat.player_health.get_condition(NetManager.local_player_id()) != PlayerCondition.Kind.ALIVE:
		_walker.let_go()
	elif _waits_to_fall() or not _work.fight():
		_walker.cease_fire()
		_play(step)
	_carry_on_when_asked()


func _play(step: StringName) -> void:
	match step:
		&"walk_in":
			_walker.go_to(_place(&"sledge"), NEAR_SLEDGE)
		&"lid_two", &"lid_five", &"lid_six":
			if step != &"lid_two" or _has_practised():
				_work_on(Work.VENTS[step])
		&"peg":
			_walker.let_go()
			_walker.look_at_point(_place(&"peg") + Vector3.UP)
		&"end_card":
			_answer_end_card()


## Reads it to the end and takes what it asks for, or stays.
func _answer_end_card() -> void:
	_walker.let_go()
	var card: EndCard = ($Main/HUD/Root/StoryHud as StoryHud).get_parts().end_card
	if not card.can_answer():
		return
	_is_playing = false
	_log("card")
	if _options.has("stay"):
		_desk.press_key(KEY_DOWN)
	_desk.press_key(KEY_ENTER)
	await get_tree().create_timer(1.0).timeout
	_log("answered", "menu=%s playing=%s" % [
		($Main/LobbyMenu as LobbyMenu).is_open(), not GameState.menu_open])
	_finish("finished")


## By the menu, which asks twice before it lets a story go.
func _go_back_to_free_roam() -> void:
	_is_playing = false
	_walker.let_go()
	_log("leaves_the_story")
	_desk.press_key(KEY_ESCAPE)
	await get_tree().create_timer(1.0).timeout
	_desk.press_button("FreeRoam")
	await get_tree().create_timer(0.5).timeout
	_log("asked", "text=%s" % _desk.text_of("FreeRoam").replace(" ", "_"))
	_desk.press_button("FreeRoam")
	await EventBus.world_kind_changed
	await get_tree().create_timer(LOOK_FIRST).timeout
	_log("yard", _desk.describe_yard())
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
		StoryState.LID_OPEN:
			_work.set_lid(vent)
		StoryState.LID_SET:
			if not _waits_to_fall():
				_work.hold("pack." + vent)
		_:
			_walker.let_go()


func _waits_to_fall() -> bool:
	return _options.get("fall-at", "") == Story.state.flag(&"step") and not _has_fallen


func _carry_on_when_asked() -> void:
	var asked: PackedStringArray = String(_options.get("carry-on-at", "")).split(":")
	var step: StringName = Story.state.flag(&"step")
	if _has_carried_on or asked[0] != step:
		return
	if asked.size() > 1 and Story.state.flag(Work.VENTS.get(step, &"")) != asked[1]:
		return
	_has_carried_on = true
	_is_playing = false
	_walker.let_go()
	_log("carries_on")
	if not Story.continue_from(Story.state.copy()):
		_finish("cannot_carry_on")


func _on_story_loaded() -> void:
	if not Story.is_active():
		return
	_level = ($Main/Sandbox/StoryLevelLoader as StoryLevelLoader).get_level()
	_work.level = _level
	_is_playing = true
	_log("loaded", "menu=%s" % ($Main/LobbyMenu as LobbyMenu).is_open())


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
	return WorldOrigin.to_world(_level.get_place(id).global_position)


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
