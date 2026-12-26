class_name TurningWheel
extends AirMover
## The wheel of a wind pump. Half its blades are gone, so it hangs back once
## in every turn, and what is bent there knocks as it goes by. Its axle lies
## along its own z.

var wheel: Node3D = Node3D.new()


func _init() -> void:
	add_child(wheel)


func pose_at(now: float) -> void:
	wheel.rotation.z = -TAU * turned_by(_turns(now), tune.hitch)


func beats_at(now: float) -> int:
	return floori(_turns(now) - 0.5)


func loudness_at(now: float) -> float:
	var push: float = Gusts.strength_at(now, place, gusts)
	return push if push >= tune.sounds_from else 0.0


## How far round it is after `turns` even ones: behind on the way up to the
## middle of each, then falling over. Pure; never goes back.
static func turned_by(turns: float, by_hitch: float) -> float:
	var share: float = fposmod(turns, 1.0)
	return share + by_hitch * sin(TAU * share) / TAU


func _turns(now: float) -> float:
	return Gusts.run_at(now, place, gusts) * tune.turns_a_second + phase
