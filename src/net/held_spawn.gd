class_name HeldSpawn
extends RefCounted
## A monster spawn a client was told of: what EnemySync._spawn carried, and
## every state the host has sent for it since, in order. It is made into a
## replica at once, or, while the client has nowhere to put the monster, held
## until a container registers.

## The kind it spawns as (an EnemySync.KINDS key) and its den.
var kind: StringName = &""
var den_index: int = -1
## Where it stands, canonical, and which way it faces, yaw in radians.
var world_position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
## Its health when the host sent it, hp.
var health: float = 0.0
## Which of the story's animals it is (Monster.roster_number); 0 for none.
var roster_number: int = 0
var states: MonsterStateQueue = MonsterStateQueue.new()


func _init(
	of: StringName, den: int, at: Vector3, facing: float, with_health: float, number: int = 0
) -> void:
	kind = of
	den_index = den
	world_position = at
	yaw = facing
	health = with_health
	roster_number = number


## Whether its numbers can be real.
func is_sane() -> bool:
	return roster_number >= 0 and world_position.is_finite() and is_finite(yaw) and is_finite(health)
