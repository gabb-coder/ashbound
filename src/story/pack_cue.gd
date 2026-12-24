class_name PackCue
extends RefCounted
## One of the story's animals that has been called and has yet to come.

## Its number (FetcherRoster), and the den it belongs to.
var number: int = 0
var den_index: int = -1
## What it heard, canonical.
var ring_position: Vector3 = Vector3.ZERO
## The health it comes with, as a share of all it can have.
var health_share: float = 1.0
## When it is to come, on StoryPacks' clock, s.
var due_at: float = 0.0


func _init(of: int, den: int, ring: Vector3, share: float, at: float) -> void:
	number = of
	den_index = den
	ring_position = ring
	health_share = share
	due_at = at


## Where `monster` places what it heard: off by as much as a sound that far
## away is, drawn by `rng`.
func heard_by(monster: Monster, rng: RandomNumberGenerator) -> Vector3:
	var distance: float = monster.get_world_position().distance_to(ring_position)
	return ring_position + NoiseRules.misplacement(distance, rng, monster.archetype.perception)
