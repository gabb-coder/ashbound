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
## When its last attack ended (its token came back after its windup
## began), session s.
var attack_ended_at: float = -INF
