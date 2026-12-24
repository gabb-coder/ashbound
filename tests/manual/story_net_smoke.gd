extends Node
## One peer of the multi-process story check. Run it through
## story_net_smoke.sh.
##
## Each peer runs the real main scene. The host starts the story and then
## hosts; at set times it changes the story, hands out lids and holds, says a
## line, and once makes a change it tells nobody of, as if it had been lost.
## A guest joins at the start, asks to hold something and, when the host has
## left, goes on by itself. Another joins late and leaves carrying a lid.
## Every peer logs its whole story twice a second, and each load. The story's
## director stands still throughout: here the host is told what happens.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --start=SECONDS, --until=SECONDS, --leave-at=SECONDS,
## --ask-hold-at=SECONDS, --go-on-at=SECONDS (one more change of its own),
## --other-version (the host's story is a version nobody else has), --lag=MS,
## --jitter=MS, --loss=PERCENT, --pace=N. Times are on the shell's timeline,
## from when the host was started: this peer counts from --start, the moment
## the shell started it. A second of it is --pace seconds of the clock, for a
## machine that takes long to load.

const TICK_SECONDS: float = 0.5
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
## Grounds that are the same in every run. A guest starts on another one, so it
## has to change to the host's.
const HOST_GROUND_SEED: int = 77
const GUEST_GROUND_SEED: int = 78

var _label: String = "peer"
var _start: float = 0.0
var _pace: float = 1.0
var _options: Dictionary[String, String] = {}
## What this peer does and when: [seconds on the timeline, Callable],
## earliest first. Not timers: those count the slow frames of loading.
var _due: Array[Array] = []
var _next_tick: float = 0.0
## Host only: guests in the order they joined.
var _guests: Array[int] = []


## Before the main scene makes its ground.
func _enter_tree() -> void:
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is StoryDirector:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	)
	_options = _parse_options(OS.get_cmdline_user_args())
	GameState.ground_seed = HOST_GROUND_SEED if _options.has("host") else GUEST_GROUND_SEED


func _ready() -> void:
	_label = _options.get("label", _label)
	_start = float(_options.get("start", "0"))
	_pace = float(_options.get("pace", "1"))
	_degrade_link()
	EventBus.session_started.connect(_log.bind("session_started"))
	EventBus.session_ended.connect(func(reason: StringName) -> void: _log("ended:%s" % reason))
	EventBus.story_loaded.connect(_log.bind("story_loaded"))
	EventBus.player_downed.connect(func(_peer_id: int) -> void: _log("downed"))
	EventBus.movement_refused.connect(func(_peer: int, _why: int) -> void: _log("refused"))
	EventBus.story_line_started.connect(
		func(line_id: StringName, _at: float) -> void: _log("line:%s" % line_id)
	)
	Story.hold_requested.connect(func(_peer_id: int, id: StringName, holding: bool) -> void:
		_log("hold_requested:%s:%s" % [id, holding])
	)
	_at(float(_options.get("until", "5")), SmokeExit.quit.bind(get_tree()))
	if _options.has("leave-at"):
		_at(float(_options["leave-at"]), NetManager.leave_game)
	if _options.has("ask-hold-at"):
		_at(float(_options["ask-hold-at"]), Story.request_hold.bind(&"vent.six", true))
	if _options.has("go-on-at"):
		_at(float(_options["go-on-at"]), Story.change.bind({&"step": &"lid_six"}))
	if _options.has("host"):
		_host()
	elif NetManager.join_game(NetManager.default_address, _port()) != OK:
		_log("cannot_join")


func _process(_delta: float) -> void:
	while not _due.is_empty() and _due[0][0] <= _now():
		var action: Callable = _due.pop_front()[1]
		action.call()
	if _now() >= _next_tick:
		_next_tick = _now() + TICK_SECONDS
		_log("tick")


func _host() -> void:
	EventBus.player_joined.connect(func(peer_id: int) -> void:
		if peer_id != NetManager.HOST_PEER_ID:
			_guests.append(peer_id)
	)
	if not Story.start_story():
		_log("cannot_start")
	await EventBus.story_loaded
	if _options.has("other-version"):
		Story.state.content_version += 1
	if NetManager.host_game(_port()) != OK:
		_log("cannot_host")
	if Story.start_story():
		_log("started_online")
	if _options.has("other-version"):
		return
	_at(7.0, _first_changes)
	_at(9.0, _lose_a_change)
	_at(9.5, Story.change.bind({&"vent.two.packed": 0.6}))
	_at(14.5, _later_changes)
	_at(17.8, Story.set_carry.bind(&"lid_two", NetManager.HOST_PEER_ID, Vector3.ZERO, 0.0))


func _first_changes() -> void:
	var now: float = NetManager.session_time()
	Story.change({&"step": &"lid_two", &"vent.two": StoryState.LID_SET, &"vent.two.packed": 0.3})
	Story.set_carry(&"lid_one", _guests[0], Vector3.ZERO, 0.5)
	Story.set_hold(&"vent.two", [NetManager.HOST_PEER_ID, _guests[0]], now, now + 60.0, false)
	Story.play_line(&"rim_station", now)


## The host's story moves on, and no message says so.
func _lose_a_change() -> void:
	Story.state.apply({&"peg": &"down"})
	Story.state.revision += 1


func _later_changes() -> void:
	var now: float = NetManager.session_time()
	Story.change({&"vent.five": StoryState.LID_SET, &"vent.five.packed": 0.5, &"stone.at": now})
	Story.set_carry(&"lid_three", _guests[1], Vector3.ZERO, 0.5)
	Story.set_hold(&"vent.five", [_guests[0], _guests[1]], now, now + 60.0, false)
	Story.play_line(&"walk_softly", now)


func _port() -> int:
	return int(_options.get("port", str(NetManager.default_port)))


func _degrade_link() -> void:
	if not (_options.has("lag") or _options.has("jitter") or _options.has("loss")):
		return
	NetManager.links.configure(
		float(_options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("loss", "0")) / PERCENT,
		hash(_label),
	)


## Calls `action` at `seconds` on the shell's timeline.
func _at(seconds: float, action: Callable) -> void:
	_due.append([seconds, action])
	_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _now() -> float:
	return _start + Time.get_ticks_msec() / MILLISECONDS_PER_SECOND / _pace


## `values` is a hash of all this peer's story holds, moments left out;
## `level` whether the story's things are in the yard; `at` where its own
## player is, canonical m.
func _log(event: String) -> void:
	var main: Node = get_node_or_null(^"Main")
	var player: Player = null
	if main != null:
		player = (main.get_node("Players") as PlayerSpawner).get_local_player()
	var loader: Node = main.get_node("Sandbox/StoryLevelLoader") if main != null else null
	var at: Vector3 = player.get_world_position() if player != null else Vector3.INF
	print((
		"SMOKE label=%s event=%s t=%.2f story=%s host=%s step=%s revision=%d values=%d moments=%d"
		+ " five=%s/%s holds=%s carries=%s lines=%s level=%s card=%s players=%d monsters=%d"
		+ " at=%.0f,%.0f end"
	) % [
		_label, event, _now(), Story.is_active(), Story.is_host(),
		Story.state.flag(&"step"), Story.state.revision, _hash_values(), _count_moments(),
		Story.state.flag(&"vent.five"), Story.state.get_value(&"vent.five.packed", 0.0),
		_describe_holds(), _describe_carries(), ",".join(Story.lines_played),
		loader != null and loader.get_child_count() == 1, _is_card_shown(main),
		GameState.player_count(), Combat.enemies.get_monsters().size(), at.x, at.z,
	])


## Whether the screen says that the host has left.
func _is_card_shown(main: Node) -> bool:
	if main == null:
		return false
	var parts: StoryParts = (main.get_node("HUD/Root/StoryHud") as StoryHud).get_parts()
	return parts != null and parts.host_left_card.visible


func _hash_values() -> int:
	var known: StoryState = Story.state.copy()
	known.forget_moments()
	var keys: Array[StringName] = known.values.keys()
	keys.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return hash(keys.map(func(key: StringName) -> String: return "%s=%s" % [key, known.values[key]]))


func _count_moments() -> int:
	return Story.state.values.keys().filter(
		func(key: StringName) -> bool: return String(key).ends_with(".at")
	).size()


## Each as id:how many are at it, and as lid:1 for carried, 0 for lying
## (and whether where it lies is where players start).
func _describe_holds() -> String:
	var texts: PackedStringArray = []
	for id: StringName in [&"vent.two", &"vent.five", &"vent.six"]:
		if Story.get_hold(id) != null:
			texts.append("%s:%d" % [id, Story.get_hold(id).peer_ids.size()])
	return ",".join(texts) if not texts.is_empty() else "none"


func _describe_carries() -> String:
	var texts: PackedStringArray = []
	for lid_id: StringName in [&"lid_one", &"lid_two", &"lid_three"]:
		var carry: StoryCarry = Story.get_carry(lid_id)
		if carry == null:
			continue
		var state: String = "carried"
		if carry.peer_id == 0:
			state = "lies@%.0f,%.0f" % [carry.world_position.x, carry.world_position.z]
		texts.append("%s:%s" % [lid_id, state])
	return ";".join(texts) if not texts.is_empty() else "none"


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
