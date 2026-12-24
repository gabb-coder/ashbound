class_name PendingStrike
extends RefCounted
## One monster's bite while the host judges it (StrikeJudge): what it was,
## where and when the jaws closed, and every player it might have caught,
## each waiting, caught, missed or passed over. Canonical metres, session
## seconds.

enum Outcome { WAITING, CAUGHT, MISSED, PASSED_OVER }

## One player the bite might have caught.
class Victim:
	extends RefCounted
	var peer: int = 0
	var player: Player
	## When this player saw the jaws close, on its own session clock, s; NAN
	## for the host's own player, which is judged where it stands.
	var view_time: float = NAN
	var outcome: Outcome = Outcome.WAITING
	## How far the bite's centre was from its capsule's core, m
	## (BiteGeometry.reach): the smaller, the squarer the bite.
	var reach: float = INF

	func _init(of_peer: int, body: Player) -> void:
		peer = of_peer
		player = body

## The biting monster's target id.
var monster_id: int = 0
## What PlayerHealth is told hurt the victim: <archetype id>_<attack id>.
var kind: StringName = &""
## hp.
var damage: float = 0.0
## When the jaws closed, the host's session clock, s.
var contact_time: float = 0.0
## The bite's sphere, and the head it bites from, at the contact.
var centre: Vector3 = Vector3.ZERO
var bite_radius: float = 0.0
var head: Vector3 = Vector3.ZERO
## Where the monster stood at the contact: where the blow comes from.
var source: Vector3 = Vector3.ZERO
## The middle of its trunk then, that carries the head.
var trunk: Vector3 = Vector3.ZERO
## A victim's capsule radius, m.
var capsule_radius: float = 0.0
## The world whose WORLD layer can block the bite.
var world: World3D
var victims: Array[Victim] = []


## Whether no victim is still waiting to be judged.
func is_settled() -> bool:
	return victims.all(func(victim: Victim) -> bool: return victim.outcome != Outcome.WAITING)


## The victims caught, the squarest bite first (ties by peer id).
func caught_nearest_first() -> Array[Victim]:
	var caught: Array[Victim] = victims.filter(
		func(victim: Victim) -> bool: return victim.outcome == Outcome.CAUGHT
	)
	caught.sort_custom(
		func(a: Victim, b: Victim) -> bool:
			return a.reach < b.reach or (is_equal_approx(a.reach, b.reach) and a.peer < b.peer)
	)
	return caught
