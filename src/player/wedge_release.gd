class_name WedgeRelease
extends RefCounted
## Looks after a body that solids may hold where it is (WedgeHold): finds out
## whether they do, and eases it out when it cannot move off by itself. For
## GroundFollower, which moves the body otherwise.

## A body that wants to go slower than this is not trying to move, m/s.
const LEAST_WANTED: float = 0.05

var hold: WedgeHold

var _settings: PlayerMovementSettings


func _init(movement_settings: PlayerMovementSettings) -> void:
	_settings = movement_settings
	hold = WedgeHold.new(movement_settings)


## Moves `body` on along its way out for a step of `delta` s, if it has one.
## Returns whether it does.
func ease_out(body: CharacterBody3D, delta: float) -> bool:
	if not hold.is_easing_out():
		hold.eased = 0.0
		return false
	body.global_position += hold.next_ease(delta)
	body.velocity = Vector3.ZERO
	return true


## Takes in a step of `delta` s in which `body` wanted to move at `wanted` m/s
## and came from `from`. Returns whether solids hold it that it could not stand
## on; `is_on_ground` says that it stands on what it can.
func look(
	body: CharacterBody3D, capsule: CapsuleShape3D, from: Vector3, wanted: Vector3,
	is_on_ground: bool, delta: float
) -> bool:
	# On its feet it is on its way where it walks, in the air where it falls.
	var way: Vector3 = wanted * Vector3(1.0, 0.0, 1.0)
	if not is_on_ground:
		way = Vector3.UP * wanted.y
	elif way.length() < LEAST_WANTED:
		reset()
		return false
	var is_stuck: bool = hold.went(way * delta, body.global_position - from, delta)
	if is_on_ground:
		hold.let_go()
	else:
		# One that pushes itself off is let go at once.
		var may_be_held: bool = is_stuck or (hold.is_held and wanted.y <= 0.0)
		hold.is_held = may_be_held and WedgeProbe.is_carried(body)
	if not is_stuck:
		return hold.is_held

	hold.look_again()
	var wish: Vector3 = Vector3(wanted.x, 0.0, wanted.z)
	if WedgeProbe.is_fast(body, wish):
		hold.ease_out(
			WedgeProbe.find_way_out(
				body, capsule, wish.normalized(), _settings.wedge_climb_height
			)
		)
	return hold.is_held


## The body was just placed somewhere else.
func reset() -> void:
	hold.let_go()
	hold.look_again()
