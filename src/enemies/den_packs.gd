class_name DenPacks
extends RefCounted
## The packs a MonsterPacks spawns by itself on the host: one at each of its
## dens once the ground is baked, pack_size monsters a few metres around the
## den (PackSpawnSettings), at points drawn by a generator seeded with the
## den's index: a den's pack starts in the same places every time, unless
## something stands there. A wiped-out pack comes back once respawn_seconds
## have passed and no player (by the positions GameState holds) is within
## respawn_clear_radius of its den, so nobody sees it appear.

## The child of a den that is its bed.
const BED: NodePath = ^"Bed"

var _container: MonsterPacks
## One per den, in den order, once the dens have been spawned.
var _packs: Array[DenPack] = []
## Seconds of physics this has run, the clock packs are wiped and come back
## on.
var _clock: float = 0.0


func _init(container: MonsterPacks) -> void:
	_container = container


## The dens in den-index order (MonsterPacks.get_dens).
func dens() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in _container.get_tree().get_nodes_in_group(_container.den_group):
		if node is Node3D:
			found.append(node)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))
	return found


## Where `monster` lives, canonical (MonsterPacks.home_of).
func home_of(monster: Monster) -> Vector3:
	var all: Array[Node3D] = dens()
	var den: int = monster.den_index
	var at_den: bool = den >= 0 and den < all.size()
	return WorldOrigin.to_world(all[den].global_position) if at_den else monster.get_world_position()


## The bed of den `den_index`, canonical; INF for none (MonsterPacks.bed_of).
func bed_of(den_index: int) -> Vector3:
	var all: Array[Node3D] = dens()
	if den_index < 0 or den_index >= all.size():
		return Vector3.INF
	var bed: Node3D = all[den_index].get_node_or_null(BED) as Node3D
	return WorldOrigin.to_world(bed.global_position) if bed != null else Vector3.INF


func is_empty() -> bool:
	return _packs.is_empty()


## Forgets every pack; its monsters are EnemySync's to free.
func clear() -> void:
	_packs.clear()


## A pack at every den, unless there are packs already.
func spawn_all() -> void:
	if not _packs.is_empty():
		return
	var all: Array[Node3D] = dens()
	for index: int in all.size():
		var pack: DenPack = DenPack.new(index, WorldOrigin.to_world(all[index].global_position))
		_packs.append(pack)
		_spawn(pack)


## Lets `delta` s pass.
func advance(delta: float) -> void:
	_clock += delta


## Brings back every pack that has been wiped out long enough, unseen.
func bring_back() -> void:
	for pack: DenPack in _packs:
		var gone_for: float = pack.wiped_for(_clock, _container.enemy_sync())
		if gone_for >= _container.respawn_seconds and not _anyone_near(pack.den_position):
			_spawn(pack)


## The monsters of den `den_index`'s pack still here and alive.
func living(den_index: int) -> Array[Monster]:
	for pack: DenPack in _packs:
		if pack.den_index == den_index:
			return pack.living(_container.enemy_sync())
	var none: Array[Monster] = []
	return none


## Where den `den_index`'s pack starts, canonical: points on the baked ground
## around its den `den`, clear of every monster here.
func spawn_points(den_index: int, den: Vector3) -> PackedVector3Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = den_index
	var taken: PackedVector3Array = PackedVector3Array()
	for monster: Monster in _container.enemy_sync().get_monsters():
		taken.append(monster.get_world_position())
	var ground: Callable = _container.baker.closest_point
	return _container.spawn.pick(den, _container.pack_size(), rng, ground, taken)


func _spawn(pack: DenPack) -> void:
	var points: PackedVector3Array = spawn_points(pack.den_index, pack.den_position)
	if points.size() < _container.pack_size():
		push_warning("Den %d has room for %d of its %d monsters" % [
			pack.den_index, points.size(), _container.pack_size()
		])
	var spawned: Array[Monster] = []
	for point: Vector3 in points:
		var facing: float = MonsterMotor.yaw_of(point - pack.den_position)
		var monster: Monster = _container.spawn_here(pack.den_index, point, facing)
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
		var near: float = GameState.get_player_position(peer_id).distance_to(point)
		if near < _container.respawn_clear_radius:
			return true
	return false
