class_name MonsterReplica
extends RefCounted
## What a client's copy of a monster (Monster.is_replica) goes by. The host's
## canonical snapshots place it (ReplicatedMotion); in that tick it enters the
## states started by then, which wait here until its view reaches them
## (MonsterStateQueue). Where it was last drawn it stays when the local origin
## moves.

var _monster: Monster
var _queue: MonsterStateQueue = MonsterStateQueue.new()
## Where it was last drawn, canonical; INF until it is.
var _drawn_at: Vector3 = Vector3.INF


func _init(monster: Monster) -> void:
	_monster = monster


## The host entered `state` at `started_at` (session s) with `param` and `aux`.
func queue_state(state: int, started_at: float, param: Vector3, aux: int) -> void:
	_queue.push(state, started_at, param, aux)


## How many states wait for the view.
func waiting_count() -> int:
	return _queue.size()


## It has been placed as it was at `view_time`: has it `enter` the states due
## by then (Monster._enter), each told how late it is, and takes the head yaw
## that came with the snapshot.
func show_at(view_time: float, enter: Callable) -> void:
	for entry: MonsterStateQueue.Entry in _queue.take_due(view_time):
		enter.call(entry.state, entry.started_at, entry.param, entry.aux, view_time - entry.started_at)
	_monster.head_yaw = _monster.motion.get_aux()
	_drawn_at = _monster.get_world_position()


## Keeps it where it was drawn, in canonical space, when the local origin
## moves; a container's OriginShiftFollower, connected first, has it there
## already.
func keep_place() -> void:
	if _drawn_at.is_finite():
		_monster.global_position = WorldOrigin.to_local(_drawn_at)
