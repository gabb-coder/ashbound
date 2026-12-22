class_name MonsterPacks
extends Node3D
## The level's monsters: their dens, the ground they find their way over, and
## the container every monster on this peer lives under (EnemySync). Only a
## scene that wants monsters has one (main.tscn, the monsters smoke).
##
## It registers with EnemySync each time it enters the tree, once its
## children are ready (so the copies a client held for it are made ready),
## and unregisters as it leaves, which takes its monsters away: on every peer
## when it is the host's. Its OriginShiftFollower (made here when the scene
## gives it none) keeps it, and so the host's monsters, in place in canonical
## space when the local origin moves; it is ready before any monster under
## it, so it moves them first.
##
## Its Minds hold what its monsters share: the Hearing every sound reaches
## them through, and one PackCoordinator per den (PackMinds).
##
## The host owns world spawning, so only it (offline too) bakes and spawns.
## bake_delay_seconds after it enters the tree it bakes the ground under
## nav_source (NavBaker); once that is ready it spawns each den's pack,
## pack_size monsters on the baked ground a few metres around the den (spawn),
## at points drawn by a generator seeded with the den's index: a den's pack
## starts in the same places every time, unless something stands there. Dens
## are the Node3Ds in den_group sorted by name, and a den's index is its place
## in that order. A wiped-out pack comes back once respawn_seconds have passed
## and no player (by the positions GameState holds) is within
## respawn_clear_radius of its den, so nobody sees it appear. Taken out of the
## tree and put back, it bakes and spawns afresh.
##
## A client never bakes or spawns: its monsters are the host's, copied. As a
## client's session starts its solo packs go (EnemySync frees them); once it
## ends, it bakes if it never has and spawns packs of its own. A bake that
## finishes while this peer is not the host spawns nothing.

## The group whose Node3Ds are this level's dens.
@export var den_group: StringName = &"monster_dens"
## What spawns at every den: its id is the kind spawned (EnemySync.KINDS),
## whose scene carries this same archetype, and it gives pack_size.
@export var archetype: MonsterArchetype = preload("res://src/enemies/archetypes/ashmaw.tres")
## Monsters to a den; 0 takes the archetype's pack_size.
@export var pack_size_override: int = 0
## The level whose collision is baked into the ground monsters walk. Left
## empty, nothing is baked and no pack spawns: the container then only holds
## monsters spawned some other way.
@export var nav_source: NodePath
## The canonical box that is baked, m. Left with no size, the baker's own
## default_bounds.
@export var nav_bounds: AABB = AABB()
## How long after this enters the tree, or after a client's session ends,
## the bake starts, s: the level's CSG collision builds in the meantime.
@export var bake_delay_seconds: float = 0.5

@export_group("Respawn")
## The least time a wiped-out pack stays gone, s.
@export var respawn_seconds: float = 120.0
## A pack comes back only while no player is within this of its den, m.
@export var respawn_clear_radius: float = 40.0

## Where each den's pack starts.
@export var spawn: PackSpawnSettings = preload("res://src/enemies/default_pack_spawn.tres")

## The EnemySync this registers with and spawns through. Set before it
## enters the tree; left null, Combat's.
var sync: EnemySync
## Bakes the ground under nav_source. Host only.
var baker: NavBaker
## What its monsters share on the host: their Hearing and each den's
## PackCoordinator.
var minds: PackMinds

## Host: one per den, in den order, once the dens have been spawned.
var _packs: Array[DenPack] = []
## Seconds until the bake is due; NAN when none is.
var _bake_in: float = NAN
## Seconds of physics this has run, the clock packs are wiped and come back
## on.
var _clock: float = 0.0


func _init() -> void:
	baker = NavBaker.new()
	baker.name = "NavBaker"
	add_child(baker)
	baker.ready_for_queries.connect(_spawn_dens)
	minds = PackMinds.new()
	minds.name = "Minds"
	add_child(minds)


func _enter_tree() -> void:
	if not get_children().any(func(child: Node) -> bool: return child is OriginShiftFollower):
		var follower: OriginShiftFollower = OriginShiftFollower.new()
		follower.name = "OriginShiftFollower"
		add_child(follower)


## Each time it enters the tree, once its children are ready (before its own
## first _ready): a monster added now is made ready as it is added.
func _notification(what: int) -> void:
	if what != NOTIFICATION_POST_ENTER_TREE:
		return
	_sync().register_container(self)
	if NetRole.is_host(self):
		_bake_in = bake_delay_seconds


func _exit_tree() -> void:
	_sync().unregister_container(self)
	_packs.clear()
	_bake_in = NAN


func _ready() -> void:
	MonsterFigure.build_ahead(EnemySync.KINDS[archetype.id])
	EventBus.session_started.connect(_on_session_started)
	EventBus.session_ended.connect(_on_session_ended.unbind(1))


func _physics_process(delta: float) -> void:
	_clock += delta
	if is_finite(_bake_in):
		_bake_in -= delta
		if _bake_in <= 0.0:
			_bake_in = NAN
			_start_bake()
	if not NetRole.is_host(self):
		return
	for pack: DenPack in _packs:
		var gone_for: float = pack.wiped_for(_clock, _sync())
		if gone_for >= respawn_seconds and not _anyone_near(pack.den_position):
			_spawn_pack(pack)


## The dens in den-index order: the Node3Ds in den_group, sorted by name.
func get_dens() -> Array[Node3D]:
	var dens: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(den_group):
		if node is Node3D:
			dens.append(node)
	dens.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))
	return dens


## Host: the monsters of den `den_index`'s pack still here and alive.
func get_pack(den_index: int) -> Array[Monster]:
	for pack: DenPack in _packs:
		if pack.den_index == den_index:
			return pack.living(_sync())
	var none: Array[Monster] = []
	return none


## Monsters to a den.
func pack_size() -> int:
	return pack_size_override if pack_size_override > 0 else archetype.pack_size


## Host: where den `den_index`'s pack starts, canonical: points on the
## baked ground around its den, drawn by a generator seeded with the index,
## clear of every monster here.
func spawn_points(den_index: int, den: Vector3) -> PackedVector3Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = den_index
	var taken: PackedVector3Array = PackedVector3Array()
	for monster: Monster in _sync().get_monsters():
		taken.append(monster.get_world_position())
	return spawn.pick(den, pack_size(), rng, baker.closest_point, taken)


func _start_bake() -> void:
	if not NetRole.is_host(self):
		return
	if baker.is_ready():
		_spawn_dens()
		return
	var source: Node3D = null
	if not nav_source.is_empty():
		source = get_node_or_null(nav_source) as Node3D
	if source != null:
		var bounds: AABB = nav_bounds if nav_bounds.has_volume() else baker.settings.default_bounds
		baker.start(source, bounds)


## Host, once the ground is baked: a pack at every den, unless there are
## packs already.
func _spawn_dens() -> void:
	if not NetRole.is_host(self) or not baker.is_ready() or not _packs.is_empty():
		return
	var dens: Array[Node3D] = get_dens()
	for index: int in dens.size():
		var pack: DenPack = DenPack.new(index, WorldOrigin.to_world(dens[index].global_position))
		_packs.append(pack)
		_spawn_pack(pack)


func _spawn_pack(pack: DenPack) -> void:
	var points: PackedVector3Array = spawn_points(pack.den_index, pack.den_position)
	if points.size() < pack_size():
		push_warning("Den %d has room for %d of its %d monsters" % [
			pack.den_index, points.size(), pack_size()
		])
	var spawned: Array[Monster] = []
	for point: Vector3 in points:
		var facing: float = MonsterMotor.yaw_of(point - pack.den_position)
		var monster: Monster = _sync().spawn(archetype.id, pack.den_index, point, facing)
		if monster != null:
			spawned.append(monster)
	pack.restart(spawned)


## Whether any player stands within respawn_clear_radius of `point`
## (canonical): every listed player, and this peer's own, which has a place
## before any session does.
func _anyone_near(point: Vector3) -> bool:
	var players: Array[int] = GameState.get_player_ids()
	players.append(NetManager.local_player_id())
	for peer_id: int in players:
		if not GameState.has_player_position(peer_id):
			continue
		if GameState.get_player_position(peer_id).distance_to(point) < respawn_clear_radius:
			return true
	return false


## A client's solo packs give way to the host's; EnemySync frees them.
func _on_session_started() -> void:
	if not NetRole.is_host(self):
		_packs.clear()
		_bake_in = NAN


## A former client spawns its own packs again, baking first if it never
## has. The host's carry on.
func _on_session_ended() -> void:
	if _packs.is_empty():
		_bake_in = bake_delay_seconds


func _sync() -> EnemySync:
	return sync if sync != null else Combat.enemies
