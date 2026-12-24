extends Node
## The whole way of the story on foot, before anything stands on it: yard,
## farm, kennels, High Ear and home, some 3 km, in the real main scene with
## plain boxes where the places will be (valley_boxes.gd). A scripted player
## walks it with the keys and the mouse (valley_walker.gd), from one Standing
## Man of valley_way.gd to the next. Run it through valley_walk.sh.
##
## User arguments (after `--`): --part=solo, host or guest, --port=N,
## --sprint, --haste=N (the world runs N times as fast; not for two peers),
## --lag=MS, --jitter=MS, --loss=PERCENT, --pictures=FOLDER (looks, instead
## of walking: valley_pictures.gd).

const Walker: GDScript = preload("res://tests/manual/valley_walker.gd")
const Way: GDScript = preload("res://tests/manual/valley_way.gd")
const Boxes: GDScript = preload("res://tests/manual/valley_boxes.gd")
const Pictures: GDScript = preload("res://tests/manual/valley_pictures.gd")
const TICKS: int = 60
const LONGEST: float = 1500.0
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
const ASIDE: float = 1.8
const SHORT: float = 3.0

var _options: Dictionary[String, String] = {"part": "solo", "haste": "1", "port": "47861"}
var _walker: Walker = Walker.new()
var _judge: MovementJudge
var _surroundings: WorldSurroundings
var _clock: float = 0.0
var _refusals: Dictionary[String, int] = {}
var _sent_back: int = 0
## Ticks on which the host had no solid ground under a player.
var _gaps: int = 0
var _dark_seconds: float = 0.0
var _leg: int = 0
var _next: int = 0
var _is_walking: bool = false
var _guest: int = 0

@onready var _spawner: PlayerSpawner = $Main/Players


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
	_walker.sprints = _options.has("sprint")
	Engine.time_scale = float(_options["haste"])
	Engine.physics_ticks_per_second = TICKS * int(_options["haste"])
	NetManager.links.configure(
		float(_options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(_options.get("loss", "0")) / PERCENT, _options["part"].hash(),
	)
	await get_tree().create_timer(1.0).timeout
	if _options["part"] == "guest":
		NetManager.join_game(NetManager.default_address, int(_options["port"]))
		while not Story.is_active() or not NetManager.is_connected_to_host():
			await get_tree().physics_frame
		await get_tree().create_timer(3.0).timeout
		($Main/LobbyMenu as LobbyMenu).set_open(false)
		_begin()
		return
	Story.start_story()
	await EventBus.story_loaded
	await get_tree().create_timer(2.0).timeout
	if _options["part"] == "host":
		_host()
	_begin()


func _host() -> void:
	NetManager.host_game(int(_options["port"]))
	EventBus.movement_refused.connect(func(_peer: int, reason: int) -> void: _refuse(reason))
	EventBus.player_joined.connect(func(peer: int) -> void:
		if peer != NetManager.HOST_PEER_ID:
			_guest = peer)
	EventBus.player_left.connect(func(peer: int) -> void:
		if peer == _guest:
			_finish("guest_left"))
	var sync: PlayerStateSync = ($Main/Players as PlayerSpawner).get_state_sync()
	sync._watch.sent_back.connect(func(_peer: int, at: Vector3) -> void:
		_sent_back += 1
		_log("sent_back", "to=%.0f,%.0f" % [at.x, at.z]))


func _begin() -> void:
	_spawner = $Main/Players
	add_child(Boxes.new())
	var generator: TerrainGenerator = ChunkManager.active.generator
	_log("begins", "poor_link=%s seed=%d sites=%d ground=%s" % [NetManager.links.is_enabled(),
		generator.ground_seed, generator.layout.stamps.size() if generator.layout != null else 0,
		_ground_digest(generator)])
	if _options.has("pictures"):
		var pictures: Pictures = Pictures.new($Main, _options["pictures"])
		add_child(pictures)
		await pictures.finished
		_finish("looked")
	elif _options["part"] != "host":
		var limits: MovementLimits = preload("res://src/net/default_movement_limits.tres")
		var movement: PlayerMovementSettings = preload("res://src/player/default_movement_settings.tres")
		_judge = MovementJudge.new(limits, movement)
		_surroundings = WorldSurroundings.new(get_viewport().find_world_3d(), limits, movement)
		_is_walking = true


func _physics_process(delta: float) -> void:
	_clock += delta
	if _guest != 0 and GameState.has_player_position(_guest):
		_watch_ground(GameState.get_player_position(_guest))
		if fmod(_clock, 30.0) < delta:
			var at: Vector3 = GameState.get_player_position(_guest)
			_log("sees", "guest=%.0f,%.0f gaps=%d refused=%s" % [at.x, at.z, _gaps, _refusals])
	if not _is_walking:
		return
	var player: Player = _spawner.get_local_player()
	if player == null:
		return
	_walker.take(player)
	_watch_ground(player.get_world_position())
	_dark_seconds += delta if ($Main/GroundVeil as GroundVeil).is_down() else 0.0
	_ask_judge(player)
	var line: PackedVector2Array = Way.LINES.values()[_leg]
	var put_down: int = _walker.gave_up_at.size()
	var is_there: bool = _walker.step_to(_beside(line, _next), delta)
	if _judge != null and _walker.gave_up_at.size() > put_down:
		_judge.expect(player.get_world_position(), _clock)
	if is_there:
		_next += 1
		if _next == line.size():
			_end_leg()
	if _clock > LONGEST:
		_finish("out_of_time")


## Past a Standing Man, not into him: `ASIDE` m to the right of him as one
## comes. A leg ends SHORT m before its last.
static func _beside(line: PackedVector2Array, index: int) -> Vector2:
	if index == 0:
		return line[0]
	var way: Vector2 = line[index - 1].direction_to(line[index])
	if index == line.size() - 1:
		return line[index] - way * SHORT
	return line[index] - way.orthogonal() * ASIDE


func _end_leg() -> void:
	_log("leg", "name=%s seconds=%.1f metres=%.0f slowest=%.1f steepest=%.0f slid=%.1f stuck=%.1f" % [
		Way.LINES.keys()[_leg], _walker.time, _walker.walked, _walker.slowest, _walker.steepest,
		_walker.slid_seconds, _walker.stuck_seconds])
	_walker.forget_leg()
	_leg += 1
	# It begins where this one ended, beside its first man.
	_next = 1
	if _leg == Way.LINES.size():
		_log("round", "late=%d gaps=%d dark=%.1f refused=%s stuck_at=%s gave_up_at=%s" % [
			ChunkManager.active.late_builds, _gaps, _dark_seconds, _refusals,
			_walker.stuck_at, _walker.gave_up_at])
		_finish("home")


## A host's judge, told of every tick as if it were a guest's report that was
## 60 ms on its way.
func _ask_judge(player: Player) -> void:
	if _options["part"] != "solo":
		return
	var verdict: MovementJudge.Verdict = _judge.judge(
		_clock, player.get_world_position(), player.get_movement_state().stance, _clock + 0.06,
		_surroundings
	)
	if verdict != MovementJudge.Verdict.ACCEPTED:
		_refuse(verdict)


func _refuse(reason: int) -> void:
	var name_of: String = MovementJudge.Verdict.find_key(reason)
	_refusals[name_of] = _refusals.get(name_of, 0) + 1
	if _refusals[name_of] < 5:
		_log("refused", "why=%s" % name_of)


func _watch_ground(at: Vector3) -> void:
	var ground: ChunkManager = ChunkManager.active
	var coord: Vector2i = TerrainSettings.chunk_at(at.x, at.z)
	if not ground.terrain.is_pad(coord) and not ground.has_chunk(coord):
		_gaps += 1


## Of the farm and what is round it, to tell whether two peers have the same.
static func _ground_digest(generator: TerrainGenerator) -> String:
	var side: int = 65
	var heights: PackedFloat32Array = []
	heights.resize(side * side)
	var corner: Vector2 = Way.FARM - Vector2.ONE * 128.0
	heights = generator.fill_rows(heights, side, 0, side, corner, 4.0)
	return heights.to_byte_array().hex_encode().sha256_text().left(12)


func _finish(how: String) -> void:
	_is_walking = false
	_guest = 0
	_walker.let_go()
	_log(how, "late=%d gaps=%d refused=%s sent_back=%d" % [
		ChunkManager.active.late_builds, _gaps, _refusals, _sent_back])
	Engine.time_scale = 1.0
	if NetManager.is_online():
		await get_tree().create_timer(1.0).timeout
		NetManager.leave_game()
	SmokeExit.quit(get_tree())


func _log(event: String, details: String = "") -> void:
	var player: Player = ($Main/Players as PlayerSpawner).get_local_player()
	var at: Vector3 = player.get_world_position() if player != null else Vector3.INF
	print("SMOKE part=%s event=%s t=%.1f at=%.0f,%.1f,%.0f %s end" % [
		_options["part"], event, _clock, at.x, at.y, at.z, details])
