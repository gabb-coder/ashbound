extends Node
## One peer of the multi-process open world check. Run it through
## world_smoke.sh, which says what happens when.
##
## Each peer runs the real main scene and plays one part from start to end,
## waiting for what the others do instead of for a time:
## - the host stands off the arena itself, sends the first client (the runner)
##   far out and later the second (the late joiner) far out another way, puts
##   that one down there and waits for it to respawn in the arena;
## - the runner runs straight on across a shift of its world origin, fires at a
##   hill and at something solid that no peer has loaded, and leaves once the
##   late joiner has respawned;
## - the late joiner only stands and looks.
## With --cheat=KIND the runner's peer breaks the rules on its run instead
## (world_cheat.gd), the host sends it back, and it plays on honestly.
##
## The host starts on one ground and the clients on another, so they have to
## change to the host's. What every peer logs is in world_log.gd.
##
## User arguments (after `--`): --part=host, runner or late, --label=NAME,
## --port=N, --cheat=speed, teleport, fly or under, --lag=MS, --jitter=MS,
## --loss=PERCENT.

const WorldLog: GDScript = preload("res://tests/manual/world_log.gd")
const WorldCheat: GDScript = preload("res://tests/manual/world_cheat.gd")
const WorldRunner: GDScript = preload("res://tests/manual/world_runner.gd")
const WorldSpots: GDScript = preload("res://tests/manual/world_spots.gd")
const FAST_SETTINGS: PlayerHealthSettings = preload("res://tests/manual/fast_player_health.tres")
const HOST_GROUND_SEED: int = 77
const CLIENT_GROUND_SEED: int = 78
## About where the host stands and where it sends the others, canonical x and
## z: exactly where depends on what stands there (world_spots.gd).
const HOST_NEAR: Vector2 = Vector2(-200.0, -60.0)
const RUN_NEAR: Vector2 = Vector2(16.0, 440.0)
const LATE_NEAR: Vector2 = Vector2(400.0, -480.0)
## The run, m. It passes the 512 m at which the origin shifts after some 70 m.
const RUN_WAY: Vector2 = Vector2(0.0, 1.0)
const RUN_LENGTH: float = 120.0
const FIRE_SECONDS: float = 0.3
## Until the sights are up, and for one round, s.
const SIGHTS_SECONDS: float = 1.0
const ONE_ROUND_SECONDS: float = 0.05
## How far above the ground a player is put down, m.
const SET_DOWN_HEIGHT: float = 0.1
## For what was just done to reach everyone, s.
const SETTLE_SECONDS: float = 3.0
const HONEST_RUN_SECONDS: float = 3.0
const HONEST_WALK_SECONDS: float = 2.0
## A peer that has waited this long for anything gives up, s.
const PATIENCE_SECONDS: float = 60.0
const FATAL_DAMAGE: float = 100.0
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
var _spots: WorldSpots
var _world_log: WorldLog
var _cheat: WorldCheat
var _runner: WorldRunner
## Clients in the order they joined, those that have left included.
var _clients: Array[int] = []
var _has_fired: bool = false
## Players this peer has heard respawn, and those it has seen leave.
var _respawned: Array[int] = []
var _left: Array[int] = []

@onready var _spawner: PlayerSpawner = $Main/Players


## Before the main scene makes its ground.
func _enter_tree() -> void:
	GameState.ground_seed = (
		HOST_GROUND_SEED if _options().get("part") == "host" else CLIENT_GROUND_SEED
	)


func _ready() -> void:
	var options: Dictionary[String, String] = _options()
	Combat.player_health.settings = FAST_SETTINGS
	_spots = WorldSpots.new(
		HOST_GROUND_SEED, HOST_NEAR, LATE_NEAR, RUN_NEAR, RUN_WAY, RUN_LENGTH
	)
	# Where the ground is compared between peers.
	_world_log = WorldLog.new(options["label"], _spawner, [
		_spots.host_at, _spots.run_from + RUN_WAY * RUN_LENGTH, _spots.late_at,
	] as Array[Vector2])
	_runner = WorldRunner.new(_spawner, _spots.run_from, RUN_WAY)
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(func(peer_id: int) -> void: _left.append(peer_id))
	EventBus.player_respawned.connect(
		func(peer_id: int, _at: Vector3) -> void: _respawned.append(peer_id)
	)
	NetManager.links.configure(
		float(options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(options.get("loss", "0")) / PERCENT,
		options["label"].hash(),
	)
	($Main/LobbyMenu as LobbyMenu).set_open(false)
	var port: int = int(options.get("port", str(NetManager.default_port)))
	if options["part"] == "host":
		_check(NetManager.host_game(port))
		_play_host(options.has("cheat"))
		return
	_check(NetManager.join_game(NetManager.default_address, port))
	if options["part"] == "late":
		_play_late()
	elif options.has("cheat"):
		_play_cheat(options["cheat"])
	else:
		_play_runner()


func _physics_process(delta: float) -> void:
	_world_log.step(delta)
	if _cheat != null:
		_cheat.step(delta)


func _play_host(is_cheated: bool) -> void:
	_spawner.get_local_player().place(_on_ground(_spots.host_at))
	await _until(func() -> bool: return _clients.size() == 1, "runner")
	await _seconds(SETTLE_SECONDS)
	_send(_clients[0], _spots.run_from)
	await _seconds(SETTLE_SECONDS)
	_world_log.write("sent_runner", "peer=%d" % _clients[0])
	if not is_cheated:
		await _until(func() -> bool: return _has_fired, "fired")
		_world_log.write("run_over")
		await _seconds(SETTLE_SECONDS)
		await _send_late_out_and_put_it_down()
	await _until(func() -> bool: return _clients[0] in _left, "runner_left")
	await _seconds(SETTLE_SECONDS)
	_world_log.write("runner_gone")
	await _until(func() -> bool: return _left.size() == 2, "late_left")
	await _leave()


func _send_late_out_and_put_it_down() -> void:
	var late: int = _clients[1]
	_send(late, _spots.late_at)
	await _seconds(SETTLE_SECONDS)
	# How soon it is there is for the unit tests: a busy machine makes it late.
	var out_there: Vector3 = _on_ground(_spots.late_at)
	await _until(ChunkManager.active.is_ready_round.bind(out_there), "ground")
	_world_log.write("spread_out", "peer=%d" % late)
	Combat.player_health.damage(late, FATAL_DAMAGE, _on_ground(_spots.late_at), &"smoke")
	await _until(func() -> bool: return late in _respawned, "respawn")
	await _seconds(SETTLE_SECONDS)
	_world_log.write("late_is_back")


func _play_runner() -> void:
	await _run_out()
	await _until(_runner.has_run.bind(RUN_LENGTH), "run")
	_runner.let_go()
	await _until(func() -> bool: return GameState.get_player_ids().size() == 3, "late")
	await _seconds(SETTLE_SECONDS)
	_world_log.write("ran")
	_runner.face_to(_spots.hill_aim)
	_runner.hold([&"fire"])
	await _seconds(FIRE_SECONDS)
	_runner.let_go()
	await _seconds(SETTLE_SECONDS)
	_runner.aim_at(_spots.wall_at)
	_runner.hold([&"aim"])
	await _seconds(SIGHTS_SECONDS)
	_runner.aim_at(_spots.wall_at)
	_world_log.write("aims_at_wall", "x=%.2f y=%.2f z=%.2f" % [
		_spots.wall_at.x, _spots.wall_at.y, _spots.wall_at.z,
	])
	_runner.hold([&"fire"])
	await _seconds(ONE_ROUND_SECONDS)
	_runner.let_go()
	_tell_fired.rpc_id(NetManager.HOST_PEER_ID)
	await _until(func() -> bool: return not _respawned.is_empty(), "respawn")
	await _seconds(2.0 * SETTLE_SECONDS)
	await _leave()


func _play_cheat(kind: String) -> void:
	await _run_out()
	await _until(func() -> bool: return GameState.get_player_ids().size() == 3, "late")
	await _seconds(HONEST_RUN_SECONDS)
	_world_log.write("cheats", "kind=%s" % kind)
	_cheat = WorldCheat.new(kind, _spawner.get_local_player(), RUN_WAY)
	await _until(func() -> bool: return _cheat.was_put_back, "put_back")
	_cheat = null
	_runner.let_go()
	_world_log.write("put_back")
	await _seconds(SETTLE_SECONDS)
	_runner.hold([&"move_forward"])
	await _seconds(HONEST_WALK_SECONDS)
	_runner.let_go()
	await _seconds(SETTLE_SECONDS)
	await _leave()


func _play_late() -> void:
	await _until(NetManager.is_connected_to_host, "session")
	await _until(func() -> bool: return not _left.is_empty(), "runner_left")
	await _seconds(SETTLE_SECONDS)
	await _leave()


## Waits to be sent out, then starts running from there.
func _run_out() -> void:
	await _until(_runner.is_at_start, "sent_out")
	# Not before the host has said where it believes this player to be.
	await _seconds(SETTLE_SECONDS + 1.0)
	_runner.face()
	_runner.hold([&"move_forward", &"sprint"])
	_world_log.write("runs")


func _on_ground(at: Vector2) -> Vector3:
	var place: Vector3 = Vector3(at.x, 0.0, at.y)
	return place + Vector3.UP * (ChunkManager.active.ground_height(place) + SET_DOWN_HEIGHT)


## The host puts `peer_id`'s player at `at`, as it does when it sends one back.
func _send(peer_id: int, at: Vector2) -> void:
	var sync: PlayerStateSync = _spawner.get_state_sync()
	sync.expect(peer_id, _on_ground(at))
	sync._receive_placement.rpc_id(peer_id, _on_ground(at))


## Leaves, and stays a moment as a solo player so the log shows that too.
func _leave() -> void:
	_world_log.write("leaving")
	NetManager.leave_game()
	await _seconds(1.0)
	_world_log.write("solo")
	SmokeExit.quit(get_tree())


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(is_so: Callable, what: String) -> void:
	var gives_up_at: float = NetManager.local_time() + PATIENCE_SECONDS
	while not is_so.call():
		if NetManager.local_time() > gives_up_at:
			_world_log.write("gave_up", "waiting_for=%s" % what)
			get_tree().quit(1)
		await get_tree().physics_frame


func _check(error: Error) -> void:
	if error != OK:
		_world_log.write("start_failed", error_string(error))
		get_tree().quit(1)


## Tells the host that the runner has done its part of the run. Belongs to the
## check, not the game, so no poor connection holds it up.
@rpc("any_peer", "call_remote", "reliable")
func _tell_fired() -> void:
	_has_fired = true


func _on_player_joined(peer_id: int) -> void:
	if peer_id != NetManager.HOST_PEER_ID:
		_clients.append(peer_id)


static func _options() -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
