class_name PackMember
extends RefCounted
## What a pack's coordinator knows of one member: where it is, which way it
## faces, what it is doing, whom it hunts and when its last attack ended.
## Canonical metres, yaw in radians, times session seconds.

## Its feet, canonical; INF until it first says.
var position: Vector3 = Vector3.INF
## Yaw, radians.
var facing: float = 0.0
## A MonsterStateId.Id.
var state: int = MonsterStateId.Id.ROAM
## The player whose hunt it is in; 0 for none.
var peer: int = 0
## When it last told the coordinator where it was, session s.
var updated_at: float = -INF
## Where it was the time before that, canonical, and when, session s.
var was_at: Vector3 = Vector3.INF
var was_updated_at: float = -INF
## When its last attack ended (its token came back after its windup
## began), session s.
var attack_ended_at: float = -INF


## How it moves across the ground, m/s, from the last two places it told of.
func velocity() -> Vector3:
	if not was_at.is_finite():
		return Vector3.ZERO
	var moved: Vector3 = position - was_at
	return Vector3(moved.x, 0.0, moved.z) / (updated_at - was_updated_at)
