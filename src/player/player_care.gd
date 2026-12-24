class_name PlayerCare
extends RefCounted
## What the story does for the crew's bodies, on the host: dresses a wound,
## and puts everybody whole at a new place (a chapter's start). PlayerHealth
## sends the outcome, as it does for a hit and for waking up.


## Host: `peer_id` gets up to `amount` hp back, never above their full health.
## Only someone up is healed, and a player just back on their feet keeps the
## rest of the time in which nothing hurts them. Returns whether it did any
## good.
static func heal(_peer_id: int, _amount: float) -> bool:
	push_warning("PlayerCare.heal: not built yet (Chapter 2, STORY)")
	return false


## Host: everybody, up, down or dead, is put at their StoryStarts.here() with
## full health, as after dying but with no mark on the ground.
static func bring_everyone() -> void:
	push_warning("PlayerCare.bring_everyone: not built yet (Chapter 2, STORY)")
