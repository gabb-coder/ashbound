class_name DenPacks
extends RefCounted
## The packs a MonsterPacks spawns by itself on the host: one at each of its
## dens once the ground is baked, pack_size monsters a few metres around the
## den (PackSpawnSettings), at points drawn by a generator seeded with the
## den's index: a den's pack starts in the same places every time, unless
## something stands there. A wiped-out pack comes back once respawn_seconds
## have passed and no player (by the positions GameState holds) is within
## respawn_clear_radius of its den, so nobody sees it appear.

var _container: MonsterPacks
## One per den, in den order, once the dens have been spawned.
var _packs: Array[DenPack] = []
## Seconds of physics this has run, the clock packs are wiped and come back
## on.
var _clock: float = 0.0


func _init(container: MonsterPacks) -> void:
	_container = container


func is_empty() -> bool:
	return _packs.is_empty()


## Forgets every pack; its monsters are EnemySync's to free.
func clear() -> void:
	_packs.clear()


## A pack at every den, unless there are packs already.
func spawn_all() -> void:
	if not _packs.is_empty():
		return
	var dens: Array[Node3D] = _container.get_dens()
	for index: int in dens.size():
		var pack: DenPack = DenPack.new(index, WorldOrigin.to_world(dens[index].global_position))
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
	var kind: StringName = _container.archetype.id
	var spawned: Array[Monster] = []
	for point: Vector3 in points:
		var facing: float = MonsterMotor.yaw_of(point - pack.den_position)
		var monster: Monster = _container.enemy_sync().spawn(kind, pack.den_index, point, facing)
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
