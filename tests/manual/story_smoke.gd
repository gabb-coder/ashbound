extends Node
## One of the friends who play Chapter 1 together in the multi-process check.
## Run it through story_smoke.sh.
##
## Each runs the real main scene and plays with the keys and the mouse alone
## (story_walkthrough_player.gd). The guest lids Vent Two while the host
## stands by, shoots and helps to pack. A late friend comes once it is
## sealed, takes the next lid and leaves with it in their hands; the guest
## picks it up where they stood and seals Vent Five. The host sets off for
## Vent Six with the last lid and leaves on the way. The guest finishes the
## chapter alone.
##
## User arguments (after `--`): --role=host, guest or late, --port=N,
## --start=SECONDS (on the shell's timeline), --until=SECONDS, --lag=MS,
## --jitter=MS, --loss=PERCENT, --stills=FOLDER, --every=SECONDS.

const Walker: GDScript = preload("res://tests/manual/story_walkthrough_player.gd")
const Work: GDScript = preload("res://tests/manual/story_walkthrough_work.gd")
const Film: GDScript = preload("res://tests/manual/story_walkthrough_film.gd")
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
const TICK_SECONDS: float = 1.0
## How near they walk to where they wait, m.
const AT_HAND: float = 1.0
## Where each waits by the sledge, from it, and the host by Vent Two, m.
const BY_SLEDGE: Dictionary[String, Vector3] = {
	"host": Vector3(3.0, 0.0, 2.0), "guest": Vector3(-3.0, 0.0, 2.0), "late": Vector3(0.0, 0.0, 4.0),
}
const BY_TWO: Vector3 = Vector3(1.6, 0.0, 1.2)
## The late one gets this far with a lid, canonical, and the host this near
## to Vent Six, m.
const LATE_GOES_TO: Vector3 = Vector3(-6.0, 0.0, 6.0)
const HOST_LEAVES_AT: float = 30.0
## How long one who has left looks on before going, s.
const LOOK_BACK_SECONDS: float = 4.0

var _role: String = "host"
var _start: float = 0.0
var _options: Dictionary[String, String] = {}
var _walker: RefCounted = Walker.new()
var _work: RefCounted = Work.new(_walker)
var _next_tick: float = 0.0
## Whose number each animal seen so far has.
var _met: Dictionary[int, int] = {}
var _refused: int = 0
var _is_done: bool = false
var _has_left: bool = false


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
	_role = _options.get("role", _role)
	_start = float(_options.get("start", "0"))
	_degrade_link()
	_listen()
	if _options.has("stills"):
		add_child(Film.new(_options["stills"], float(_options.get("every", "4"))))
	var port: int = int(_options.get("port", str(NetManager.default_port)))
	if _role != "host":
		if NetManager.join_game(NetManager.default_address, port) != OK:
			_log("cannot_join")
		return
	Story.start_story()
	await EventBus.story_loaded
	if NetManager.host_game(port) != OK:
		_log("cannot_host")


func _listen() -> void:
	EventBus.session_started.connect(func() -> void:
		($Main/LobbyMenu as LobbyMenu).set_open(false)
		_log("session"))
	EventBus.session_ended.connect(func(reason: StringName) -> void: _log("ended:%s" % reason))
	EventBus.story_loaded.connect(func() -> void: _log("loaded"))
	EventBus.story_step_changed.connect(func(_chapter: StringName, step: StringName) -> void:
		_log("step:%s" % step))
	EventBus.story_line_started.connect(func(line: StringName, _at: float) -> void:
		_log("line:%s" % line))
	EventBus.story_changed.connect(func(key: StringName, value: Variant) -> void:
		if String(key).begins_with("vent.") and value is StringName:
			_log("%s:%s" % [key, value]))
	EventBus.story_hold_changed.connect(_on_hold_changed)
	EventBus.story_carry_changed.connect(_on_carry_changed)
	EventBus.player_downed.connect(func(peer_id: int) -> void: _log("downed:%d" % peer_id))
	EventBus.movement_refused.connect(func(_peer: int, _why: int) -> void: _refused += 1)


func _physics_process(_delta: float) -> void:
	_note_animals()
	if _now() >= _next_tick:
		_next_tick = _now() + TICK_SECONDS
		_log("tick")
	if _now() >= float(_options.get("until", "300")):
		_finish("out_of_time")
	var player: Player = _local_player()
	var level: StoryLevel = _level()
	if _is_done or _has_left or player == null or level == null:
		return
	_walker.take(player)
	_work.level = level
	if _walker.map == null:
		_learn_the_way()
	if Combat.player_health.get_condition(NetManager.local_player_id()) != PlayerCondition.Kind.ALIVE:
		_walker.let_go()
	elif not _work.fight():
		_walker.cease_fire()
		_play(Story.state.flag(&"step"))


func _play(step: StringName) -> void:
	match step:
		&"":
			_walker.let_go() # The host's word of the story is still on its way.
		&"peg":
			_walker.let_go()
			_walker.look_at_point(_place(&"peg") + Vector3.UP)
		&"end_card":
			_finish("finished")
		&"walk_in":
			_wait_by(_place(&"sledge") + BY_SLEDGE[_role])
		_:
			call("_play_" + _role, step)


func _play_host(step: StringName) -> void:
	var vent: StringName = Work.VENTS[step]
	if step == &"lid_two" and Story.state.flag(vent) == StoryState.LID_SET:
		_work.hold("pack." + vent)
	elif step == &"lid_two":
		_wait_by(_place(vent) + BY_TWO)
	elif step == &"lid_five":
		_wait_by(_place(&"sledge") + BY_SLEDGE[_role])
	else:
		_work.set_lid(vent)
		var is_near: bool = _walker.at().distance_to(_place(vent)) < HOST_LEAVES_AT
		if is_near and Story.carried_by(NetManager.local_player_id()) != &"":
			_leave()


func _play_guest(step: StringName) -> void:
	var vent: StringName = Work.VENTS[step]
	var is_mine: bool = step == &"lid_two" or not NetManager.is_online()
	# The late one is to have the second lid first.
	if step == &"lid_five" and Story.get_carry(&"lid.b") != null:
		is_mine = Story.get_carry(&"lid.b").peer_id in [0, NetManager.local_player_id()]
	if not is_mine:
		_wait_by(_place(&"sledge") + BY_SLEDGE[_role])
	elif Story.state.flag(vent) == StoryState.LID_OPEN:
		_work.set_lid(vent)
	elif Story.state.flag(vent) == StoryState.LID_SET:
		_work.hold("pack." + vent)
	else:
		_walker.let_go()


func _play_late(step: StringName) -> void:
	if step != &"lid_five":
		_wait_by(_place(&"sledge") + BY_SLEDGE[_role])
	elif Story.carried_by(NetManager.local_player_id()) == &"":
		_work.hold("take.lid.b")
	elif _walker.go_to(LATE_GOES_TO, AT_HAND):
		_leave()


func _wait_by(point: Vector3) -> void:
	if _walker.go_to(point, AT_HAND):
		_walker.stop_holding()


func _leave() -> void:
	_has_left = true
	_walker.let_go()
	_log("leaves")
	NetManager.leave_game()
	await get_tree().create_timer(LOOK_BACK_SECONDS).timeout
	_finish("left")


## A guest's machine knows no ways through the yard, but a person does.
func _learn_the_way() -> void:
	var map: NavBaker = NavBaker.new()
	add_child(map)
	map.start($Main/Sandbox, map.settings.default_bounds)
	_walker.map = map


func _finish(how: String) -> void:
	if _is_done:
		return
	_is_done = true
	_log(how)
	_walker.let_go()
	if NetManager.is_online():
		NetManager.leave_game()
	SmokeExit.quit(get_tree())


func _note_animals() -> void:
	for monster: Monster in Combat.enemies.get_monsters():
		if _met.get(monster.get_target_id(), -1) != monster.roster_number:
			_met[monster.get_target_id()] = monster.roster_number
			_log("animal:%d=%d" % [monster.get_target_id(), monster.roster_number])


func _on_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _from: float, _until: float, completed: bool
) -> void:
	_log("%s:%s:%d" % ["finished" if completed else "hold", id, peer_ids.size()])


func _on_carry_changed(lid: StringName, peer_id: int, at: Vector3, _yaw: float) -> void:
	_log("carry:%s:%s" % [lid, "carried" if peer_id != 0 else "%.1f,%.1f" % [at.x, at.z]])


func _level() -> StoryLevel:
	var main: Node = get_node_or_null(^"Main")
	if main == null:
		return null
	return (main.get_node(^"Sandbox/StoryLevelLoader") as StoryLevelLoader).get_level() as StoryLevel


func _local_player() -> Player:
	var main: Node = get_node_or_null(^"Main")
	return (main.get_node(^"Players") as PlayerSpawner).get_local_player() if main != null else null


func _place(id: StringName) -> Vector3:
	return WorldOrigin.to_world(_level().get_place(id).global_position)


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
	return _start + Time.get_ticks_msec() / MILLISECONDS_PER_SECOND


## `lids` is where each is drawn in this peer's yard, canonical m, `lights`
## how bright the three vents are, `drawn` how many players have a lid in
## their hands and `lines` how many lines have been said.
func _log(event: String) -> void:
	var player: Player = _local_player()
	var at: Vector3 = player.get_world_position() if player != null else Vector3.INF
	var lids: PackedStringArray = []
	var lights: PackedStringArray = []
	var card: bool = false
	if _level() != null and _level().is_node_ready():
		for lid: Lid in _level().get_node(^"Lids").get_children():
			var there: Vector3 = WorldOrigin.to_world(lid.global_position)
			lids.append("%.0f,%.0f" % [there.x, there.z] if lid.visible else "carried")
		for vent: Vent in _level().get_node(^"Vents").get_children():
			lights.append("%.1f" % vent.get_look().light)
		var parts: StoryParts = ($Main/HUD/Root/StoryHud as StoryHud).get_parts()
		card = parts != null and parts.host_left_card.visible
	print((
		"SMOKE role=%s event=%s t=%.2f step=%s online=%s hp=%.0f lids=%s lights=%s lines=%d"
		+ " card=%s refused=%d animals=%d at=%.0f,%.0f end"
	) % [
		_role, event, _now(), Story.state.flag(&"step"), NetManager.is_online(),
		Combat.player_health.get_health(NetManager.local_player_id()), ";".join(lids),
		";".join(lights), Story.lines_played.size(), card, _refused,
		Combat.enemies.get_monsters().size(), at.x, at.z,
	])
