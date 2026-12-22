class_name MovementSurroundings
extends RefCounted
## What the host knows of the world round a place a player reports being at.
## MovementJudge asks it; places are canonical, the player's feet. This one
## knows nothing, and so holds nothing against anyone: WorldSurroundings is
## the one that looks.


## Whether a player could be there at all.
func is_in_world(_at: Vector3) -> bool:
	return true


## Height of the ground there, m; -INF where that is not known.
func ground_height(_at: Vector3) -> float:
	return -INF


## Whether anything but the ground holds a body up there, no more than
## `reach` metres under its feet.
func is_held_up(_at: Vector3, _reach: float) -> bool:
	return true


## Whether all the ground on the straight way from one place to the other is
## too steep to stand on or climb.
func is_too_steep(_from: Vector3, _to: Vector3) -> bool:
	return false


## Whether a monster is near enough to be shoving a body there along.
func is_near_monster(_at: Vector3) -> bool:
	return false


## Whether one is, and the body is low enough to be on its back.
func is_carried(_at: Vector3) -> bool:
	return false
