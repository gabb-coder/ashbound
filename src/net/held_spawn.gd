class_name HeldSpawn
extends RefCounted
## A monster spawn a client was told of while it had nowhere to put the
## monster: what EnemySync._spawn carried, and every state the host has
## sent for it since, in order. Made into a replica once a container
## registers.

## The kind it spawns as (an EnemySync.KINDS key) and its den.
var kind: StringName = &""
var den_index: int = -1
## Where it stands, canonical, and which way it faces, yaw in radians.
var world_position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
## Its health when the host sent it, hp.
var health: float = 0.0
var states: MonsterStateQueue = MonsterStateQueue.new()


func _init(of: StringName, den: int, at: Vector3, facing: float, with_health: float) -> void:
	kind = of
	den_index = den
	world_position = at
	yaw = facing
	health = with_health
