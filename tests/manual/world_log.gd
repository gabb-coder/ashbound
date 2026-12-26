extends RefCounted
## What each peer of world_smoke.gd logs: a line twice a second and one for
## everything that happens. Every line holds
##   seed, ground     the ground's seed, and a hash of its heights round the
##                    three places of the check
##   h0 h1 h2         the height of what a ray meets first straight down at
##                    those places, m: solid ground here, or worked out
##   near0 near1 near2  chunks that are solid here round those places
##   late, refused    ChunkManager.late_builds; refusals of movement (host)
##   gaps             physics ticks in which another player this peer keeps
##                    ground for had none under it (host)
##   shifts           shifts of this peer's origin
## and for every player, as drawn here, by peer id: x y z its canonical
## position, c the furthest its feet were from the ground since the last line,
## and round whether all the ground kept round a player is there.
##
## Other lines: struck (where a round landed, and on what), sent_back (host),
## refused.

const TICK_SECONDS: float = 0.5
## A ray this far up and down from the ground meets it wherever it is, m.
const RAY_REACH: float = 20.0

var _label: String
var _spawner: PlayerSpawner
var _places: Array[Vector2]
var _next_tick: float = 0.0
var _hash: String = ""
var _refused: int = 0
var _gaps: int = 0
var _shifts: int = 0
## Peer id to how far off the ground it was at the worst, signed, m.
var _off_ground: Dictionary[int, float] = {}


func _init(label: String, spawner: PlayerSpawner, places: Array[Vector2]) -> void:
	_label = label
	_spawner = spawner
	_places = places
	_hash = _hash_ground()
	EventBus.ground_seed_changed.connect(func(_seed: int) -> void:
		_hash = _hash_ground()
		# On a poor link the others may be there before the ground they are on.
		_off_ground.clear())
	EventBus.world_origin_shifted.connect(func(_shift: Vector3) -> void: _shifts += 1)
	EventBus.movement_refused.connect(_on_movement_refused)
	Combat.rounds.round_landed.connect(_on_round_landed)
	var watch: MovementWatch = spawner.get_state_sync()._watch
	watch.sent_back.connect(func(peer_id: int, at: Vector3) -> void:
		write("sent_back", "peer=%d %s" % [peer_id, _place(at)]))


## Once a physics tick.
func step(delta: float) -> void:
	for player: Player in _players():
		var at: Vector3 = player.get_world_position()
		var id: int = player.get_multiplayer_authority()
		var off: float = at.y - ChunkManager.active.ground_height(at)
		if absf(off) >= absf(_off_ground.get(id, 0.0)):
			_off_ground[id] = off
		if NetManager.is_host() and not _is_solid_under(id):
			_gaps += 1
	_next_tick -= delta
	if _next_tick <= 0.0:
		_next_tick += TICK_SECONDS
		write("tick")


func write(event: String, details: String = "") -> void:
	var ground: ChunkManager = ChunkManager.active
	var line: String = "SMOKE label=%s event=%s %s id=%d count=%d seed=%d ground=%s" % [
		_label, event, details, NetManager.local_peer_id(), _spawner.player_count(),
		GameState.ground_seed, _hash,
	]
	for index: int in _places.size():
		line += " h%d=%.3f near%d=%d" % [index, _ray_height(index), index, _solid_round(index)]
	line += " late=%d refused=%d gaps=%d shifts=%d" % [
		ground.late_builds, _refused, _gaps, _shifts,
	]
	for player: Player in _players():
		var id: int = player.get_multiplayer_authority()
		var at: Vector3 = player.get_world_position()
		line += " x%d=%.2f y%d=%.2f z%d=%.2f c%d=%.3f round%d=%s" % [
			id, at.x, id, at.y, id, at.z, id, _off_ground.get(id, 0.0), id,
			"yes" if ground.is_ready_round(at) else "no",
		]
	_off_ground.clear()
	print(line + " end")


func _players() -> Array[Player]:
	var found: Array[Player] = []
	found.assign(_spawner.get_children().filter(func(child: Node) -> bool: return child is Player))
	return found


## Whether there is solid ground where the host believes player `id` to be.
func _is_solid_under(id: int) -> bool:
	if not GameState.has_player_position(id):
		return true
	var at: Vector3 = GameState.get_player_position(id)
	var coord: Vector2i = TerrainSettings.chunk_at(at.x, at.z)
	return ChunkManager.active.terrain.is_pad(coord) or ChunkManager.active.has_chunk(coord)


func _solid_round(index: int) -> int:
	var middle: Vector2i = TerrainSettings.chunk_at(_places[index].x, _places[index].y)
	var count: int = 0
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			count += int(ChunkManager.active.has_chunk(middle + Vector2i(x, z)))
	return count


func _ray_height(index: int) -> float:
	var at: Vector3 = Vector3(_places[index].x, 0.0, _places[index].y)
	at.y = ChunkManager.active.ground_height(at)
	var hit: Dictionary = WorldRay.cast(
		_spawner.get_viewport().find_world_3d().direct_space_state,
		WorldOrigin.to_local(at + Vector3.UP * RAY_REACH),
		WorldOrigin.to_local(at + Vector3.DOWN * RAY_REACH),
	)
	return NAN if hit.is_empty() else WorldOrigin.to_world(hit["position"]).y


func _hash_ground() -> String:
	var bytes: PackedByteArray = []
	for place: Vector2 in _places:
		var job: HeightJob = TerrainChunk.plan(
			ChunkManager.active.generator, TerrainSettings.chunk_at(place.x, place.y)
		)
		job.finish()
		bytes.append_array(job.get_heights().to_byte_array())
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode().left(12)


static func _place(at: Vector3) -> String:
	return "x=%.2f y=%.2f z=%.2f" % [at.x, at.y, at.z]


func _on_movement_refused(peer_id: int, reason: int) -> void:
	_refused += 1
	write("refused", "peer=%d reason=%s" % [peer_id, MovementJudge.Verdict.find_key(reason)])


## `fired` tells rounds apart: every peer has the same time for one round.
func _on_round_landed(shot: Shot, hit: HitscanResult, _velocity: Vector3, _owned: bool) -> void:
	var met: Node = hit.collider as Node
	write("struck", "by=%d fired=%.5f %s on=%s" % [
		shot.shooter_peer_id, shot.fire_time, _place(WorldOrigin.to_world(hit.end_position)),
		met.name.validate_node_name() if met != null else &"nothing",
	])
