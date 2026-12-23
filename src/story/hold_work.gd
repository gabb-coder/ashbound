class_name HoldWork
extends RefCounted
## How far a hold under way has got, counted by the host: work done in the
## time its players put in, each as much as the next. It is only as good as
## who is at it, so it is told of every change of them. Holds no reference
## to the scene. Times are s on the session clock, shares 0 to 1.

var peer_ids: PackedInt32Array = []

## How long one player alone takes for all of it.
var _seconds: float
## The share done as of `_since`.
var _share: float
var _since: float


func _init(seconds: float, share: float, now: float) -> void:
	_seconds = maxf(seconds, 0.0)
	_share = clampf(share, 0.0, 1.0)
	_since = now


## From `now` on, `new_peer_ids` are at it.
func set_peers(new_peer_ids: PackedInt32Array, now: float) -> void:
	_share = share_at(now)
	_since = now
	peer_ids = new_peer_ids


func share_at(now: float) -> float:
	if _seconds == 0.0:
		return 1.0
	return clampf(_share + maxf(now - _since, 0.0) * peer_ids.size() / _seconds, 0.0, 1.0)


func is_done(now: float) -> bool:
	return not peer_ids.is_empty() and now >= ends_at()


## When these players will be done with it, INF for nobody.
func ends_at() -> float:
	if peer_ids.is_empty():
		return INF
	return _since + (1.0 - _share) * _seconds / peer_ids.size()


## When these players would have had to start with nothing done to be where
## they are, so that the share of the time gone by is the share done.
func started_at() -> float:
	if peer_ids.is_empty():
		return _since
	return _since - _share * _seconds / peer_ids.size()
