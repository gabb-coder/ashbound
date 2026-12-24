class_name PlayerCare
extends RefCounted
## What the story does for the crew's bodies, on the host: dresses a wound,
## and puts everybody whole at a new place (a chapter's start). PlayerHealth
## sends the outcome, as it does for a hit and for waking up.


## Host: `peer_id` gets up to `amount` hp back, never above their full health.
## Only someone up is healed, and a player just back on their feet keeps the
## rest of the time in which nothing hurts them. Returns whether it did any
## good.
static func heal(peer_id: int, amount: float) -> bool:
	return Combat.player_health.heal(peer_id, amount)


## Host: everybody, up, down or dead, is put at their StoryStarts.here() with
## full health, as after dying but with no mark on the ground (WakeMarks).
## Does nothing where the story has no place for them.
static func bring_everyone() -> void:
	var crew: Array[int] = GameState.get_player_ids()
	if crew.is_empty():
		crew.append(NetManager.local_player_id())
	for index: int in crew.size():
		var at: Vector3 = StoryStarts.here(index)
		if at.is_finite():
			Combat.player_health.bring(crew[index], at)
