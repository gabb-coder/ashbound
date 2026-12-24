extends Node
## One of the friends in the multi-process check of Chapter 2. Run it through
## story_acre_smoke.sh, which says what each part is about.
##
## Each runs the real main scene and plays with the keys and the mouse alone
## (story_walkthrough_acre.gd). The host puts the story where the part begins
## (AcreStates), hosts, waits until all are in, and sets the part going; what
## follows waits for what happens, never for a clock.
##
## User arguments (after `--`): --role=NAME ("host" hosts), --part=on, wander,
## apart, join, left or fall, --at=X,Z (where the friend has wandered to),
## --players=N (the host waits for so many), --step=STEP (where the part
## begins), --port=N, --until=SECONDS, --lag=MS, --jitter=MS, --loss=PERCENT.

const Walker: GDScript = preload("res://tests/manual/story_walkthrough_player.gd")
const Work: GDScript = preload("res://tests/manual/story_walkthrough_work.gd")
const Parts: GDScript = preload("res://tests/manual/story_acre_smoke_parts.gd")
const Acre: GDScript = preload("res://tests/manual/story_walkthrough_acre.gd")
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
const IN_THE_AIR: Vector3 = Vector3(0.0, 30.0, -30.0)
const TICK_SECONDS: float = 0.5

var _options: Dictionary[String, String] = {}
var _role: String = "host"
var _part: String = ""
var _walker: RefCounted = Walker.new()
var _work: RefCounted = Work.new(_walker)
var _acre: RefCounted = Acre.new(_walker, _work)
var _next_tick: float = 0.0
var _refused: int = 0
## Whether it plays now, as the order says.
var plays: bool = false
## Whether it shoots into the air.
var shoots: bool = false
var _is_done: bool = false
## What it does when, in this part of the check.
var _parts: RefCounted


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
	_role = _options.get("role", _role)
	_part = _options.get("part", "")
	_parts = Parts.new(self, _acre, _options)
	_degrade_link()
	_listen()
	var port: int = int(_options.get("port", str(NetManager.default_port)))
	if _role == "host":
		_parts.host(port)
	elif NetManager.join_game(NetManager.default_address, port) != OK:
		log_event("cannot_join")


func _listen() -> void:
	EventBus.session_started.connect(func() -> void:
		($Main/LobbyMenu as LobbyMenu).set_open(false)
		log_event("session")
		if _role != "host":
			_parts.be_a_guest(_role))
	EventBus.session_ended.connect(func(reason: StringName) -> void: log_event("ended:%s" % reason))
	EventBus.story_loaded.connect(func() -> void:
		_acre.begin_again()
		log_event("loaded"))
	EventBus.story_step_changed.connect(func(_chapter: StringName, step: StringName) -> void:
		log_event("step:%s" % step))
	EventBus.story_changed.connect(func(key: StringName, value: Variant) -> void:
		if key in [&"coat", &"tin", &"note.tag"]:
			log_event("%s:%s" % [key, value]))
	EventBus.player_died.connect(func(peer_id: int) -> void: log_event("died:%d" % peer_id))
	EventBus.player_respawned.connect(func(peer_id: int, _at: Vector3) -> void:
		if peer_id == NetManager.local_player_id():
			_acre.has_fallen = true
			_acre.begin_again()
			log_event("put"))
	EventBus.movement_refused.connect(func(_peer: int, _why: int) -> void: _refused += 1)


func _physics_process(_delta: float) -> void:
	if _now() >= _next_tick:
		_next_tick = _now() + TICK_SECONDS
		log_event("tick")
	if _now() >= float(_options.get("until", "100")):
		finish("out_of_time")
	var player: Player = _local_player()
	if _is_done or player == null or level() == null:
		return
	_walker.take(player)
	_work.level = level()
	var is_up: bool = (
		Combat.player_health.get_condition(NetManager.local_player_id())
		== PlayerCondition.Kind.ALIVE)
	if shoots:
		_walker.shoot(_walker.eyes() + IN_THE_AIR)
	elif not plays or not is_up or not Story.is_active():
		_walker.let_go()
	elif not _acre.fight():
		_walker.cease_fire()
		_acre.play(Story.state.flag(StoryState.STEP))


func finish(how: String) -> void:
	if _is_done:
		return
	_is_done = true
	log_event(how)
	_walker.let_go()
	if NetManager.is_online():
		NetManager.leave_game()
	SmokeExit.quit(get_tree())


func level() -> StoryLevel:
	var main: Node = get_node_or_null(^"Main")
	if main == null:
		return null
	return (main.get_node(^"Sandbox/StoryLevelLoader") as StoryLevelLoader).get_level() as StoryLevel


func _local_player() -> Player:
	var main: Node = get_node_or_null(^"Main")
	return (main.get_node(^"Players") as PlayerSpawner).get_local_player() if main != null else null


func _degrade_link() -> void:
	if not (_options.has("lag") or _options.has("jitter") or _options.has("loss")):
		return
	NetManager.links.configure(
		float(_options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("loss", "0")) / PERCENT,
		hash(_role),
	)


func _now() -> float:
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND


## `values` is a hash of the whole story, moments and all; `down` how many
## drones lie on the ground, `card` and `menu` whether the end card and the
## menu are up, `left` whether the screen says that the host has gone.
func log_event(event: String) -> void:
	var player: Player = _local_player()
	var at: Vector3 = player.get_world_position() if player != null else Vector3.INF
	var parts: StoryParts = null
	if has_node(^"Main/HUD/Root/StoryHud"):
		parts = ($Main/HUD/Root/StoryHud as StoryHud).get_parts()
	print((
		"SMOKE role=%s event=%s t=%.2f chapter=%s step=%s online=%s hp=%.0f rounds=%d"
		+ " revision=%d values=%s down=%d card=%s menu=%s left=%s refused=%d animals=%d"
		+ " at=%.1f,%.1f end"
	) % [
		_role, event, _now(), Story.state.flag(StoryState.CHAPTER),
		Story.state.flag(StoryState.STEP), NetManager.is_online(),
		Combat.player_health.get_health(NetManager.local_player_id()),
		_walker.ammunition() if _walker.get_player() != null else 0,
		Story.state.revision, _hash_values(), _count_down(),
		parts != null and parts.end_card.visible,
		has_node(^"Main/LobbyMenu") and ($Main/LobbyMenu as LobbyMenu).is_open(),
		parts != null and parts.host_left_card.visible, _refused,
		Combat.enemies.get_monsters().size(), at.x, at.z,
	])


func _hash_values() -> String:
	var texts: PackedStringArray = []
	for key: StringName in Story.state.values:
		texts.append("%s=%s" % [key, Story.state.values[key]])
	texts.sort()
	return "%x" % ",".join(texts).hash()


func _count_down() -> int:
	return get_tree().get_nodes_in_group(&"target_dummies").filter(func(drone: Node) -> bool:
		return drone is TargetDummy and not (drone as TargetDummy).get_damageable().is_alive()
	).size()
