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


## Puts `monster`, already prepared, under the container at `world_position`
## (canonical) turned to `yaw` (radians).
func add(monster: Monster, world_position: Vector3, yaw: float) -> void:
	var at: Transform3D = Transform3D(Basis(Vector3.UP, yaw), WorldOrigin.to_local(world_position))
	monster.transform = container.global_transform.affine_inverse() * at
	var id: int = monster.get_target_id()
	_monsters[id] = monster
	monster.tree_exited.connect(_on_left.bind(id, monster))
	container.add_child(monster)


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


## A monster gone some other way, as with a container freed without
## unregistering.
func _on_left(id: int, monster: Monster) -> void:
	if _monsters.get(id) == monster:
		_monsters.erase(id)
		EventBus.enemy_despawned.emit(id)
