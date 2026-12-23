class_name MovementTrack
extends RefCounted
## What one real player did, physics tick by physics tick, for judging it as
## a host would (MovementReplay). Places are canonical.

const TICKS: int = 60

var places: PackedVector3Array = []
var stances: PackedByteArray = []
## Ticks at which the player learnt the host had respawned it.
var respawns: Array[int] = []
## Ticks at which it learnt the host had put it down (true) or let it up.
var words: Dictionary[int, bool] = {}
## Ticks at which it learnt that a lid was in its hands (true) or out of them.
var lids: Dictionary[int, bool] = {}


func note(player: Player) -> void:
	places.append(player.get_world_position())
	stances.append(PlayerStateFlags.stance_of(player.get_state_flags()))


func seconds() -> float:
	return float(places.size()) / TICKS


## Fastest across the ground over any `window` ticks, m/s.
func fastest(window: int) -> float:
	var most: float = 0.0
	for tick: int in range(window, places.size()):
		var moved: Vector3 = places[tick] - places[tick - window]
		if not _was_placed(tick - window, tick):
			most = maxf(most, Vector2(moved.x, moved.z).length())
	return most * TICKS / window


func _was_placed(from: int, to: int) -> bool:
	for tick: int in respawns:
		if tick >= from and tick <= to:
			return true
	return false
