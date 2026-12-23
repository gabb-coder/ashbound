class_name MonsterCorpse
extends RefCounted
## What becomes of a monster's body on the host once it is dead: it lies
## where it fell for corpse_seconds, then sinks sink_depth through the ground
## over sink_seconds, placed (not driven) by a smoothstep of the time since it
## began, at any tick rate.

var _monster: Monster
## Where it started to sink, canonical; INF until it does.
var _sink_from: Vector3 = Vector3.INF


func _init(monster: Monster) -> void:
	_monster = monster


## One physics tick of `delta` s, `dead_for` s after it died. Returns whether
## it has sunk away.
func lie(dead_for: float, delta: float) -> bool:
	var archetype: MonsterArchetype = _monster.archetype
	var sinking_for: float = dead_for - archetype.corpse_seconds
	if sinking_for < 0.0:
		_monster.drive(Vector3.ZERO, _monster.motor.facing, delta)
		return false
	if not _sink_from.is_finite():
		_sink_from = _monster.get_world_position()
		_monster.collision_mask = 0
	var depth: float = archetype.sink_depth * smoothstep(0.0, archetype.sink_seconds, sinking_for)
	_monster.global_position = WorldOrigin.to_local(_sink_from + Vector3.DOWN * depth)
	return sinking_for >= archetype.sink_seconds
