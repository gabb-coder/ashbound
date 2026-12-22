class_name DenPack
extends RefCounted
## One den's pack as the host's MonsterPacks keeps it: which den it is, where
## that den stands (canonical), the monsters spawned there (by target id, so
## that one freed since is simply no longer found), and since when they have
## all been dead or gone. World spawning only: nothing here thinks.

## The den's place in MonsterPacks' den order, and the seed its spawn points
## are drawn with.
var den_index: int = -1
## Where the den stands, canonical.
var den_position: Vector3 = Vector3.ZERO
## The target ids of the monsters spawned for it last time.
var members: PackedInt64Array = PackedInt64Array()
## When it was first found wiped out (MonsterPacks' clock, s); NAN while a
## member lives.
var wiped_at: float = NAN


func _init(index: int, at: Vector3) -> void:
	den_index = index
	den_position = at


## The members `sync` still has, alive.
func living(sync: EnemySync) -> Array[Monster]:
	var alive: Array[Monster] = []
	for id: int in members:
		var monster: Monster = sync.get_monster(id)
		if monster != null and not monster.is_queued_for_deletion() and monster.damageable.is_alive():
			alive.append(monster)
	return alive


## How long the pack has been wiped out at `now` (MonsterPacks' clock, s) by
## what `sync` has: every member dead or gone, or none spawned. NAN while any
## lives. The first call that finds it wiped starts the count.
func wiped_for(now: float, sync: EnemySync) -> float:
	if not living(sync).is_empty():
		wiped_at = NAN
		return NAN
	if is_nan(wiped_at):
		wiped_at = now
	return now - wiped_at


## Starts the pack again with the monsters `spawned` and no wipe noted.
func restart(spawned: Array[Monster]) -> void:
	members.clear()
	for monster: Monster in spawned:
		members.append(monster.get_target_id())
	wiped_at = NAN
