class_name Percept
extends RefCounted
## One thing a monster sensed: a sound it heard, a hit it took, or a player
## it has spotted. It says where (canonical), when (the host's tick stamp,
## LagCompensation.stamp(), s on the session clock), how sure it is of the
## place and what kind of thing it was. It never says who made it.

## What was sensed, in rising order of how much it matters: a monster
## attends to a spotted player before a threatening noise, that before the
## bearing of a hit, that before a packmate's call, and that before a sound
## of someone about. What its kind cannot leave alone (LURE) comes before
## everything but a player.
enum Kind { NONE, PRESENCE, CALL, HIT, THREAT, LURE, SIGHT }

## How sure it is of a player it saw where it saw it.
const SEEN_CERTAINTY: float = 1.0

var kind: Kind = Kind.NONE
## Where it was, canonical. For a hit, the bearing it came from.
var position: Vector3 = Vector3.ZERO
## When it was sensed: the host's tick stamp, s.
var time: float = 0.0
## How sure it is of `position`, 0 to 1.
var certainty: float = 0.0
## Heard: the id of the sound set.
var sound_id: StringName = &""
## SIGHT: the player spotted.
var peer_id: int = 0
## HIT: the damage, hp, the zone struck and the way the round was going (a
## unit vector, or zero when the hit gave none).
var amount: float = 0.0
var zone: StringName = &""
var direction: Vector3 = Vector3.ZERO
## HIT: when the round met the monster, on the pose stamp's clock (the pose
## the host judged a claim against: its rewound moment); NAN when the hit
## did not say, which then struck the pose the tick before `time` set.
var met_at: float = NAN


func _init(
	of_kind: Kind = Kind.NONE, at: Vector3 = Vector3.ZERO, sensed_at: float = 0.0,
	sure: float = 0.0,
) -> void:
	kind = of_kind
	position = at
	time = sensed_at
	certainty = sure


## Whether `a` matters more than `b`: it is of a more pressing kind, or of
## the same kind and newer.
static func outranks(a: Percept, b: Percept) -> bool:
	if a.kind != b.kind:
		return a.kind > b.kind
	return a.time > b.time
