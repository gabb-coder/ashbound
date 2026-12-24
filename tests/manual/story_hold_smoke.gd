extends Node
## One peer of the multi-process check of holding E and carrying. Run it
## through story_hold_smoke.sh.
##
## Each peer runs the real main scene with the story under way, and in it a
## HoldYard in place of the story's own level (story_smoke.sh has that one).
## Its player is driven by the same input actions a person's keys raise: it
## walks to things, holds E on them, carries, taps E. Every peer logs ten
## times a second what it knows and draws of everyone.
##
## User arguments (after `--`): --role=host, guest or late, --port=N,
## --start=SECONDS, --until=SECONDS, --lag=MS, --jitter=MS, --loss=PERCENT.
## Times are seconds on the shell's timeline, which is 0 as the host was
## started; this peer was started at --start.

const TICK_SECONDS: float = 0.1
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
## Where things are, canonical m: the first two lids, the vent and the
## ammunition by where the host and the first guest start, the third lid by
## where the next one does.
const LIDS_AT: Array[Vector3] = [
	Vector3(-8.0, 0.5, 98.0), Vector3(-14.0, 0.5, 98.0), Vector3(-2.0, 0.5, 97.0),
]
const VENT_AT: Vector3 = Vector3(-8.0, 0.1, 86.0)
const AMMO_AT: Vector3 = Vector3(-4.0, 0.5, 86.0)
## Half way to the vent, where the guest puts the lid down for a while.
const HALFWAY: Vector3 = Vector3(-8.0, 0.0, 92.0)
## Alone; two are to be done sooner.
const PACK_SECONDS: float = 6.0
## How near a player walks to what it walks to, m.
const NEAR: float = 1.3
## A peer leaves this long before it quits, so that nothing is sent to a scene
## that is gone, s.
const LEAVE_SECONDS: float = 0.6
const LOOK_DOWN: float = -0.6

var _role: String = "host"
var _start: float = 0.0
var _options: Dictionary[String, String] = {}
## What this peer does and when: [seconds on the timeline, Callable].
var _due: Array[Array] = []
var _next_tick: float = 0.0
## Where the player is walking to, or INF.
var _goal: Vector3 = Vector3.INF
var _refused: int = 0


func _enter_tree() -> void:
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is StoryLevel:
			node.queue_free()
	)
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""


func _ready() -> void:
	_role = _options.get("role", _role)
	_start = float(_options.get("start", "0"))
	_degrade_link()
	EventBus.session_ended.connect(func(reason: StringName) -> void: _log("ended:%s" % reason))
	EventBus.movement_refused.connect(func(_peer: int, _why: int) -> void: _refused += 1)
	EventBus.story_hold_changed.connect(_on_hold_changed)
	EventBus.noise_made.connect(func(sound: SoundSet, _where: Vector3, _loudness: float, _by: int) -> void:
		if sound == HoldYard.AMMO_SOUND:
			_log("magazine"))
	var until: float = float(_options.get("until", "5"))
	_at(until - LEAVE_SECONDS, NetManager.leave_game)
	_at(until, SmokeExit.quit.bind(get_tree()))
	match _role:
		"host":
			_plan_host()
			_host()
		"guest":
			_plan_guest()
			_join()
		"late":
			_plan_late()
			_join()


func _physics_process(_delta: float) -> void:
	while not _due.is_empty() and _due[0][0] <= _now():
		var action: Callable = _due.pop_front()[1]
		action.call()
	_walk()
	if _now() >= _next_tick:
		_next_tick = _now() + TICK_SECONDS
		_log("tick")


func _host() -> void:
	Story.start_story()
	await EventBus.story_loaded
	_add_yard()
	if NetManager.host_game(_port()) != OK:
		_log("cannot_host")


func _join() -> void:
	_add_yard()
	if NetManager.join_game(NetManager.default_address, _port()) != OK:
		_log("cannot_join")


func _add_yard() -> void:
	var yard: HoldYard = HoldYard.new()
	yard.lids_at = LIDS_AT
	yard.vent_at = VENT_AT
	yard.ammo_at = AMMO_AT
	yard.pack_seconds = PACK_SECONDS
	add_child(yard)


func _plan_guest() -> void:
	# The click that closes a menu does not fire.
	_at(6.0, _press.bind(&"fire"))
	_at(6.2, _release.bind(&"fire"))
	_at(6.5, _press.bind(&"fire"))
	_at(6.9, _release.bind(&"fire"))
	_at(7.0, _go.bind(LIDS_AT[0]))
	_hold(8.0, 9.2)
	_at(9.5, _go.bind(HALFWAY))
	_at(9.5, _press.bind(&"sprint"))
	_hold(13.5, 13.6)
	_hold(15.0, 16.2)
	_at(16.5, _go.bind(VENT_AT))
	_hold(20.0, 21.4)
	_hold(22.5, 28.0)
	_at(28.5, _go.bind(AMMO_AT))
	_hold(31.0, 32.2)


func _plan_host() -> void:
	_at(10.0, _go.bind(VENT_AT + Vector3(-1.0, 0.0, 0.0)))
	_hold(24.0, 28.0)


## Leaves with a lid in its hands.
func _plan_late() -> void:
	_at(18.0, _go.bind(LIDS_AT[2]))
	_hold(20.0, 21.2)
	_at(21.5, _go.bind(LIDS_AT[2] + Vector3(6.0, 0.0, 0.0)))
	_at(25.5, NetManager.leave_game)


func _hold(from: float, until: float) -> void:
	_at(from, _press.bind(&"interact"))
	_at(until, _release.bind(&"interact"))


## As a person would with the menu closed.
func _press(action: StringName) -> void:
	GameState.menu_open = false
	Input.action_press(action)


func _release(action: StringName) -> void:
	Input.action_release(action)


func _go(to: Vector3) -> void:
	_goal = to


## Faces the goal, walks up to it, and then looks at it.
func _walk() -> void:
	var player: Player = _local_player()
	if player == null or not _goal.is_finite():
		return
	var way: Vector3 = _goal - player.get_world_position()
	way.y = 0.0
	var turn: float = wrapf(atan2(-way.x, -way.z) - player.get_yaw(), -PI, PI)
	player.apply_look(Vector2(-turn, player.get_pitch() - LOOK_DOWN))
	if way.length() > NEAR:
		_press(&"move_forward")
	else:
		_release(&"move_forward")
		_goal = Vector3.INF


func _local_player() -> Player:
	for player: Player in _players():
		if player.is_local():
			return player
	return null


func _players() -> Array[Player]:
	var players: Array[Player] = []
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		players.append(node as Player)
	return players


func _port() -> int:
	return int(_options.get("port", str(NetManager.default_port)))


func _degrade_link() -> void:
	if not (_options.has("lag") or _options.has("jitter") or _options.has("loss")):
		return
	NetManager.links.configure(
		float(_options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("loss", "0")) / PERCENT,
		hash(_role),
	)


## Calls `action` at `seconds` on the shell's timeline.
func _at(seconds: float, action: Callable) -> void:
	_due.append([seconds, action])
	_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _now() -> float:
	return _start + Time.get_ticks_msec() / MILLISECONDS_PER_SECOND


func _on_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _from: float, _until: float, completed: bool
) -> void:
	_log("%s:%s:%d" % ["finished" if completed else "hold", id, peer_ids.size()])


## `mine` is the lid this peer's own player carries, `free` whether its hands
## are free for the weapon, `drawn` how many players are drawn with a lid and
## `slung` how many of other peers' players have their weapon out of hand.
func _log(event: String) -> void:
	var me: Player = _local_player()
	var at: Vector3 = me.get_world_position() if me != null else Vector3.INF
	var speed: float = Vector2(me.velocity.x, me.velocity.z).length() if me != null else 0.0
	var mine: StringName = Story.carried_by(NetManager.local_player_id())
	print((
		"SMOKE label=%s event=%s t=%.2f story=%s players=%d mine=%s free=%s target=%s speed=%.1f"
		+ " drawn=%d slung=%d carries=%s vent=%s/%.2f ammo=%d refused=%d at=%.1f,%.1f,%.1f end"
	) % [
		_role, event, _now(), Story.is_active(), GameState.player_count(),
		mine if mine != &"" else &"none", me == null or me.get_hands_link().allows_weapon(),
		me.get_hands_link().get_target() if me != null else &"", speed,
		_count(func(player: Player) -> bool:
			return (player.get_hands_link().get_node(^"CarryLook") as CarryLook).is_showing_lid()),
		_count(func(player: Player) -> bool:
			return not player.is_local() and not player.get_hands_link().allows_weapon()),
		_describe_carries(), Story.state.flag(HoldYard.VENT),
		Story.state.get_value(HoldYard.PACKED, 0.0),
		me._weapon.ammo_in_magazine if me != null else 0, _refused, at.x, at.y, at.z,
	])


func _count(is_so: Callable) -> int:
	return _players().filter(is_so).size()


## Each lid that was ever moved: carried, or where it lies.
func _describe_carries() -> String:
	var texts: PackedStringArray = []
	for lid_id: StringName in HoldYard.LIDS:
		var carry: StoryCarry = Story.get_carry(lid_id)
		if carry == null:
			continue
		var state: String = "carried"
		if carry.peer_id == 0:
			state = "lies@%.1f,%.1f" % [carry.world_position.x, carry.world_position.z]
		texts.append("%s:%s" % [lid_id, state])
	return ";".join(texts) if not texts.is_empty() else "none"
