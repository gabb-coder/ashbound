class_name Shot
extends RefCounted
## One round leaving a barrel: everything its flight depends on. Every peer
## that knows these draws the same path, and the host checks hits against it.

const DIRECTION_LENGTH_TOLERANCE: float = 0.01

## Where the round started, as a canonical world position.
var origin: Vector3 = Vector3.ZERO
## The way the barrel pointed: a unit vector.
var direction: Vector3 = Vector3.FORWARD
## When it was fired, in seconds on the session clock.
var fire_time: float = 0.0
var weapon: WeaponData
var shooter_peer_id: int = 0


static func create(
	from: Vector3, along: Vector3, at_time: float, with: WeaponData, shooter: int
) -> Shot:
	var shot: Shot = Shot.new()
	shot.origin = from
	shot.direction = along
	shot.fire_time = at_time
	shot.weapon = with
	shot.shooter_peer_id = shooter
	return shot


## Whether numbers received over the network could describe a shot at all.
static func is_plausible(from: Vector3, along: Vector3, at_time: float) -> bool:
	return (
		from.is_finite()
		and along.is_finite()
		and is_finite(at_time)
		and absf(along.length() - 1.0) <= DIRECTION_LENGTH_TOLERANCE
	)
