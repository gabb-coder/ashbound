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
## nav_source (NavBaker); once that is ready it spawns each den's pack, and
## brings back those wiped out (DenPacks). Taken out of the tree and put back,
## it bakes and spawns afresh. In the story it bakes, but spawns nothing
## (automatic): its animals are fetchers and come when they are called
## (StoryPacks).
##
## A place of the story away from the arena has one of its own (site_nav): it
## takes the ground baked for that place, keeps to its own archetype and dens
## (den_group), and its monsters are one pack that comes and goes with it. It
## is not the container EnemySync puts others under, so there can be any
## number, and a client, whose copies all live under the scene's own, need not
## have it at all.
##
## A client never bakes or spawns: its monsters are the host's, copied. As a
## client's session starts its solo packs go (EnemySync frees them); once it
## ends, it bakes if it never has and spawns packs of its own. A bake that
## finishes while this peer is not the host spawns nothing.

## What lives here in the story.
const FETCHER: MonsterArchetype = preload("res://src/enemies/archetypes/fetcher.tres")

## The group whose Node3Ds are this level's dens.
@export var den_group: StringName = &"monster_dens"
## What spawns at every den: its id is the kind spawned (MonsterKinds),
## whose scene carries this same archetype, and it gives pack_size.
@export var archetype: MonsterArchetype = preload("res://src/enemies/archetypes/ashmaw.tres")
## Whether it spawns the dens' packs, and brings them back, by itself. Off
## while the story is played.
@export var automatic: bool = true
## Monsters to a den; 0 takes the archetype's pack_size.
@export var pack_size_override: int = 0
## The level whose collision is baked into the ground monsters walk. Left
## empty, nothing is baked and no pack spawns: the container then only holds
## monsters spawned some other way.
@export var nav_source: NodePath
## The canonical box that is baked, m. Left with no size, the baker's own
## default_bounds.
@export var nav_bounds: AABB = AABB()
## The ground of the place this is for, baked beforehand: in place of baking
## nav_source, and what makes this a place's own packs. Null for the level's.
@export var site_nav: SiteNav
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
## Host: there is a single player for its monsters to face, so they give up
## sooner (MonsterArchetype.yield_health_share_alone). StoryPacks keeps it.
var one_player: bool = false

## While it is set for the story: what lives here in free roam, and whether
## it is automatic then.
var _roaming: MonsterArchetype
var _roaming_automatic: bool = true
## Host: the packs it spawned at its dens.
var _packs: DenPacks = DenPacks.new(self)
## Seconds until the bake is due; NAN when none is.
var _bake_in: float = NAN


func _init() -> void:
	baker = NavBaker.new()
	baker.name = "NavBaker"
	add_child(baker)
	baker.ready_for_queries.connect(_spawn_dens)
	minds = PackMinds.new()
	minds.name = "Minds"
	add_child(minds)


func _enter_tree() -> void:
	_suit_world_kind()
	# A place's is part of a level with a follower of its own: two move it twice.
	top_level = site_nav != null
	if not get_children().any(func(child: Node) -> bool: return child is OriginShiftFollower):
		var follower: OriginShiftFollower = OriginShiftFollower.new()
		follower.name = "OriginShiftFollower"
		add_child(follower)


## Each time it enters the tree, once its children are ready (before its own
## first _ready): a monster added now is made ready as it is added.
func _notification(what: int) -> void:
	if what != NOTIFICATION_POST_ENTER_TREE:
		return
	if site_nav == null:
		enemy_sync().register_container(self)
	if NetRole.is_host(self):
		_bake_in = bake_delay_seconds


func _exit_tree() -> void:
	enemy_sync().unregister_container(self)
	_packs.clear()
	_bake_in = NAN


func _ready() -> void:
	MonsterFigure.build_ahead(MonsterKinds.scene_of(archetype.id))
	EventBus.world_kind_changed.connect(_on_world_kind_changed.unbind(1))
	EventBus.session_started.connect(_on_session_started)
	EventBus.session_ended.connect(_on_session_ended.unbind(1))


func _physics_process(delta: float) -> void:
	_packs.advance(delta)
	if is_finite(_bake_in):
		_bake_in -= delta
		if _bake_in <= 0.0:
			_bake_in = NAN
			_start_bake()
	if automatic and NetRole.is_host(self):
		_packs.bring_back()


## The dens in den-index order: the Node3Ds in den_group, sorted by name.
func get_dens() -> Array[Node3D]:
	return _packs.dens()


## Where `monster` lives, canonical: its den, else where it is now; and where
## one of den `den_index` lies down when it is beaten: the den's child "Bed",
## INF for a den without one.
func home_of(monster: Monster) -> Vector3:
	return _packs.home_of(monster)


func bed_of(den_index: int) -> Vector3:
	return _packs.bed_of(den_index)


## Host: the monsters of den `den_index`'s pack still here and alive.
func get_pack(den_index: int) -> Array[Monster]:
	return _packs.living(den_index)


## Monsters to a den.
func pack_size() -> int:
	return pack_size_override if pack_size_override > 0 else archetype.pack_size


## Host: where den `den_index`'s pack starts, canonical (DenPacks).
func spawn_points(den_index: int, den: Vector3) -> PackedVector3Array:
	return _packs.spawn_points(den_index, den)


## Host: a monster of what lives here, for den `den_index`, under this
## (EnemySync.spawn).
func spawn_here(
	den_index: int, at: Vector3, yaw: float, roster_number: int = 0, health: float = -1.0
) -> Monster:
	return enemy_sync().spawn(archetype.id, den_index, at, yaw, roster_number, health, self)


## The EnemySync its monsters are spawned through.
func enemy_sync() -> EnemySync:
	return sync if sync != null else Combat.enemies


func _start_bake() -> void:
	if not NetRole.is_host(self):
		return
	if baker.is_ready():
		_spawn_dens()
		return
	if site_nav != null:
		if not site_nav.is_of_land_here():
			push_warning("%s was baked for another land: its monsters stand still" % name)
			return
		baker.start_prepared(site_nav)
		return
	if nav_source.is_empty():
		return
	var source: Node3D = get_node_or_null(nav_source) as Node3D
	if source != null:
		var bounds: AABB = nav_bounds if nav_bounds.has_volume() else baker.settings.default_bounds
		baker.start(source, bounds)


## Host, once the ground is baked: a pack at every den, unless there are
## packs already or it is not automatic.
func _spawn_dens() -> void:
	if automatic and NetRole.is_host(self) and baker.is_ready():
		_packs.spawn_all()


## Fetchers that come when called in the story; as the scene has it in free
## roam. A place's own keep to what they are.
func _suit_world_kind() -> void:
	if site_nav != null:
		return
	var in_story: bool = GameState.world_kind == GameState.WorldKind.STORY
	if in_story == (_roaming != null):
		return
	if in_story:
		_roaming = archetype
		_roaming_automatic = automatic
	archetype = FETCHER if in_story else _roaming
	automatic = _roaming_automatic and not in_story
	if not in_story:
		_roaming = null
	minds.take_archetype(archetype)


## A guest learnt what its host plays, or is back to its own.
func _on_world_kind_changed() -> void:
	_suit_world_kind()
	MonsterFigure.build_ahead(MonsterKinds.scene_of(archetype.id))
	_spawn_dens()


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
