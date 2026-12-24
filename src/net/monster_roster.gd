class_name MonsterRoster
extends RefCounted
## The monsters one peer has, by target id, and the container they live
## under: the scene's MonsterPacks. Raises EventBus.enemy_despawned as each
## monster goes, whichever way it goes, so that every enemy_spawned EnemySync
## raises on a peer is matched by one despawn there.

var container: MonsterPacks

var _monsters: Dictionary[int, Monster] = {}


## Whether monsters can be added now: a container is set and in the tree.
func has_container() -> bool:
	return is_instance_valid(container) and container.is_inside_tree()


## Puts `monster`, already prepared, under `packs` (the container, left out)
## at `world_position` (canonical) turned to `yaw` (radians).
func add(
	monster: Monster, world_position: Vector3, yaw: float, packs: MonsterPacks = container
) -> void:
	var at: Transform3D = Transform3D(Basis(Vector3.UP, yaw), WorldOrigin.to_local(world_position))
	monster.transform = packs.global_transform.affine_inverse() * at
	var id: int = monster.get_target_id()
	_monsters[id] = monster
	monster.tree_exited.connect(_on_left.bind(id, monster))
	packs.add_child(monster)


## Makes a replica of the host's monster `target_id` as `held` describes it
## (its kind, den, number, place, health and the states sent since), spawned through
## `sync`, and puts it under the container.
func add_replica(target_id: int, held: HeldSpawn, sync: EnemySync) -> Monster:
	var monster: Monster = MonsterKinds.scene_of(held.kind).instantiate()
	monster.prepare(target_id, held.kind, held.den_index, true, sync)
	monster.roster_number = held.roster_number
	add(monster, held.world_position, held.yaw)
	monster.damageable.catch_up(held.health)
	for entry: MonsterStateQueue.Entry in held.states.take_due(INF):
		monster.queue_state(entry.state, entry.started_at, entry.param, entry.aux)
	return monster


func has(id: int) -> bool:
	return _monsters.has(id)


## The monster with target id `id`, or null.
func get_monster(id: int) -> Monster:
	return _monsters.get(id)


func monsters() -> Array[Monster]:
	return _monsters.values()


func size() -> int:
	return _monsters.size()


## Takes monster `id` away: forgets it, says so, and frees it.
func release(id: int) -> void:
	var monster: Monster = _monsters.get(id)
	if not _monsters.erase(id):
		return
	EventBus.enemy_despawned.emit(id)
	if is_instance_valid(monster):
		monster.queue_free()


## Releases every monster that `test` (Monster -> bool) picks.
func release_where(test: Callable) -> void:
	for id: int in _monsters.keys():
		if test.call(_monsters[id]):
			release(id)


## As release_where(), and has them out of the tree at once rather than at
## the end of the frame: the host's monsters can carry the same ids, and can
## arrive before the frame is over.
func make_way(test: Callable) -> void:
	for id: int in _monsters.keys():
		var monster: Monster = _monsters[id]
		if test.call(monster):
			release(id)
			monster.get_parent().remove_child(monster)


## A monster gone some other way, as with a container freed without
## unregistering.
func _on_left(id: int, monster: Monster) -> void:
	if _monsters.get(id) == monster:
		_monsters.erase(id)
		EventBus.enemy_despawned.emit(id)
